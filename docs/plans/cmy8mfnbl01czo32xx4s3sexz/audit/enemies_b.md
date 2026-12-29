# Audit: enemy documents, batch B (13 files)

Audited on 2026-12-29 at commit dcde76d7. All of it was read-only.

**Summary.** The 13 files hold 3,041 lines and 297,155 characters.

- **Build state.** 8 files have a `Build state` blockquote: defense_turret L8-11, hacker_frigate L12-16, twin_laser_drone L7-13, laser_tender L9-14, support_ship L6-11, missile_corvette L6-10, ram_corvette L6-11 and sniper L6-11. That is 45 lines in all. 3 more files have a status or plan header without the words: fighter L7-12, gatling_interceptor L8-9 and razor_drone L8-9.
- **History pointers.** There are 41 `docs/plans/` pointers, 4 `docs/epics-done/` pointers and 2 `docs/ideas/` pointers. 56 headings carry history.
- **Inbound links.** The only anchored inbound link is `docs/game-reference.md:36 → hacker_frigate/ENEMY.md#variants`. It does not break, because the gate requires `## Variants`. There is one more in `docs/plans/`. So 0 anchored links will break. Five prose pointers name headings that will be renamed: `global_enemy_ai.md:53` and `enemy-roster.md:127` ("fighter → *Squad*"), `carrier/ENEMY.md:305` ("swarm → *Screening …*"), gatling L207 ("→ *Idle profile*") and `enemy-roster.md:263` ("→ *Convergence fire*").
- **New discrepancy candidates: 5 in the files.**
  - Fighter, Gatling and Support Ship: the "Hub idle" text says ring orbit, but the configs ship LOOP, LOOP and ESCORT.
  - Swarm: the doc says the boost lead is `SWARM_BOOST_LEAD`; the code uses the scaled config `boost_lead`.
  - Ram: the doc says "immune to EMP", but an EMP zone or mine stuns it. Related undecided row: `discrepancies.md:72`.
- **Outside the files: 2.** `enemy-roster.md:296` leaves out the Razor's `pulse` route action. `enemy-roster.md:258` repeats `GatlingRouteActions`.
- **Invented route-action classes.** The known row applies to 8 files: fighter, gatling, swarm, razor, twin_laser_drone, missile_corvette, ram_corvette and sniper.
- **Facts living elsewhere: about 53.** They are mostly threat cost, hub patrol, hazard and wreck profile, which squad messages a ship posts, and level-1 placement.
- **Shared blocks across many files:**
  1. The "Encounter lifecycle (Phase 13)" paragraph is byte-identical in 11 files, all except defense_turret and twin_laser_drone. Every number in it is already on `encounters.md` Stats. Delete it.
  2. "Assault: route actions" is the same two-paragraph block in 12 files, all except the turret.
  3. Every Difficulty section opens with "route … stay Normal" (10 files). That line is already on `difficulty.md`.
  4. The idle-profile mechanism sentence appears in mine_layer, missile_corvette, ram_corvette and sniper. The Carrier hangar-child ESCORT paragraph appears in fighter, gatling and swarm.
  5. The known gap "attack can start off-screen … phase 17's scope" appears in 7 files.
  6. Score values appear in the Stats of most files. Points belong only to `scoring.md`.
- **System pages hold element values, against the border rules:**
  - `attack_warnings.md` Stats: the Hacker's 1.6 s and the Swarm's 0.12 s.
  - `health_and_armour.md` Stats: the Ram plates and the Support Ship's repair and shield values. Its regen 3.0 / 1.5 / 4.0 is stated only there.
  - `jamming_and_emp.md` Stats: the Hacker lock per level.
- **Missing on owner pages:**
  - `BEAMS.md`: the twin fairness row, and export rows for `sweep_arc_deg` and `sweep_rate`.
  - `ROCKETS.md`: the per-level turn rates of the Cluster and Warhead rockets, and `lead_max`.
- **Recommendation for the hijack pulse:** keep it as a section of `hacker_frigate/ENEMY.md`. It has one firer.

Notation: "already there" means the owning system page already states the rule, so the element's text can be cut to a link.
"Keep" means the text is specific to the element. Line numbers refer to the current files.

## fighter

**1. Size and headings.** 354 lines, 32,977 characters.

| Line | Heading | Content |
|---|---|---|
| L16 | Stats | 2 columns, numbers inline |
| L29 | Scene | nodes, pools, a pool-parent trap |
| L44 | Brain phases | pass geometry, every phase |
| L101 | Squad (t9, epic §2.5) | roles, rendezvous, window |
| L138 | Weapons (epic §2.4.2) | legs, mode choice, burst |
| L154 | Route fire | |
| L170 | Cover (Phase 6 t14) | entry, hold, exit |
| L223 | Config | history of fields |
| L233 | Spawn notes | |
| L239 | Level 1 | |
| L247 | Design checklist | |
| L273 | Difficulty | the tagged fields, no per-level table |
| L282 | Tests | |
| L292 | Files | |
| L303 | Hub idle (t12, epic §2.10, X2) | |
| L318 | Encounter lifecycle | |
| L322 | Squad reactions | heading holds a plans path |
| L345 | Idle profile | heading holds a plans path |
| L350 | Assault: route actions | |

**2. Template mapping.**
- L3-5 (Role and Fantasy) become the two-sentence summary.
- Stats becomes Stats, with a Setting column added. Scene becomes Implementation › Scene.
- L44-99 splits:
  - Design › Behaviour: lead-in, pass, wide turn, second pass, written with no names.
  - Implementation › Brain and phases.
  - L89-94 (Assault rules) goes to Design › Assault and Open Space.
- Squad becomes Brain and phases, plus one Design line that links `squads.md`.
- Weapons becomes Implementation › Weapons. Its telegraph goes to Design › Telegraphs.
- Route fire (L154) and the boilerplate at L350 become Route actions.
- Cover becomes one Design paragraph plus Implementation.
- Config dissolves into Stats.
- Spawn notes and Level 1 become Spawning. Tests and Files keep their sections.
- L303, L318, L322 and L345 become Encounter use.
- No home in the template:
  - L37, the pool-parent trap. Belongs in the BulletPool recipe in `global.md`, or in Scene.
  - L96-99, measured against a moving player. Belongs in Known gaps or Tests.

**3. Repeated shared rules.**
- L101-115 roles, "at most three shoot", rear dry passes: `squads.md` › Roles. Already there. Keep `flank_lane_gap`, `rear_standoff_radius`, `lead_wait_max` and `flank_stagger`.
- L118-120 attack window: `squads.md` › The attack window. Already there. Keep the Fighter's own timing: it opens at RUN_IN and closes at EXTEND.
- L170-221 cover: `wrecks_and_cover.md` L121 has it as one line. Keep every entry, exit and swoop rule, and the L218 explosive-wreck bait.
- L148, L261 and L271, "yellow then red, never white": `attack_warnings.md` L46-47. Already there.
- L154-168, the route rules (only in view, direction fixed, no randomness, refused cue): `enemy_routes.md` › Attacking at marked points. Already there. Keep the counts and gaps.
- L273-280 Difficulty: the factors are already on `difficulty.md`. The doc has no per-level values, so no second Stats table is needed unless the next phase computes one.
- L303-316 Hub idle: `enemy_behaviour.md` › Open Space. Already there. Keep `idle_radius`, `idle_speed` and the ranges.
- L318-320 Encounter lifecycle: boilerplate. Delete.
- L322-343 Squad reactions: `squads.md` › What each message does has the summary. Keep the table as Implementation.
- L345-348 Idle profile: `squads.md` › Waiting as a group already says "loop behind the lead". The L348 hangar-child ESCORT paragraph is the shared block (also gatling L207 and swarm L259); its code is in `global_enemy_ai.md` L253-259. Cut it to one sentence and a link.

**4. History to remove.**
- L1 "(formerly the Light Assault Ship)" and L4 "Phase 15".
- The status block L7-12 works as a Build state. It holds 4 plans paths on L11-12.
- L172: a plans path and "epic plan §2.12".
- L322 and L345: plans paths in the headings. 7 plans pointers in all.
- Prose history:
  - L46 "t12 … Ph6 t14", L49 "epic §2.4.1", L61-62 "t9", L69, L83, L94 "t16".
  - L130 "(Phase 14 t1, `DECISIONS.md`)", L132 "the task plan's §Risks", L198.
  - L225-231: the whole Config prose ("t8b added", "the epic's K5 lever").
  - L271 "phase 17's scope", L285, L343 "§42".
- History headings: L101, L138, L170, L303, L318, L322, L345.

**5. Inbound links.** No anchored links, and none in plans or epics-done. Prose pointers to renamed headings: `docs/architecture/modules/global_enemy_ai.md:53` and `docs/enemy-roster.md:127` ("→ *Squad*"), and gatling ENEMY.md L207 ("→ *Idle profile*"). Reword them.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Posts BEGIN_ATTACK at RUN_IN | `global_enemy_ai.md:220`, `squads.md:145` | Encounter use |
| Hub patrol `fighters` | `encounters.md:171`, `open_space.md:290` | stays there; at most one link |
| `threat_cost` 2 | `encounters.md:221` | stays there |
| Hazard profile 0.8 / 60 / 0.1, `wreck_chance` 0.2 | the comparison table in `enemy-roster.md` from L696 | Stats rows |
| `fighter.gd` re-applies `collision_damage` | `assault.md:462` | one line in Scene |

Level 1's per-level variants (`assault_levels.md:478, 483`) are level facts and stay there.

**7. Truth check.** Everything checked matches:
- `fighter_config.tres`: `max_health` 60, `collision_damage` 20, `aimed_damage` 8, `forward_damage` 6, `max_speed` 300, `turn_rate` 1.8 (radius 166.7), `forward_range` 325, `mode_hysteresis` 60, `engage_seconds` 6.0, `passes` 2. The cover group matches.
- `fighter.tscn`: AimedPool 20, ForwardPool 8.
- `fighter_route_actions.gd`: aimed 4 / 0.12 / 0.25, forward 6 / 0.08 / 0.2.
- `fighter_brain.gd`: REACTION_LEAD 1.2, REACTION_HOLD 24.0, CORVETTE_FOLLOW_DELAY 1.0.

**New candidate:**
- L307 says IDLE is "a slow ring orbit", but `fighter_config.tres:idle_profile = 1` (LOOP), which L347 also says. The doc contradicts itself and the code flies a loop.

Known row: `FighterRouteActions` at L4 and L157.

**9. Estimate.** About 240-270 lines and 24k characters. Effort L: the geometry is dense and has to be split between Design and Implementation.
- Risks: keep every bare test name exact (`test_fighter.gd`, `test_fighter_squad.gd`, `test_fighter_reactions.gd`, `test_burst_clock.gd`, `test_dubins_path.gd`, …; all exist).
- The verb must stay "Can you evade its attack run?", which matches the roster.

## gatling_interceptor

**1. Size and headings.** 213 lines, 18,491 characters.

| Line | Heading | Content |
|---|---|---|
| L13 | Stats | |
| L27 | Behaviour & Movement | phase table, flank, sides, swings, route fire, convergence |
| L96 | Config exports | |
| L117 | Spawn notes | |
| L125 | Level 1 | |
| L131 | Design checklist | |
| L159 | Difficulty | |
| L171 | Tests | |
| L180 | Files | |
| L192 | Hub idle (t12, epic §2.10, X2) | |
| L201 | Encounter lifecycle | |
| L205 | Idle profile | heading holds a plans path |
| L209 | Assault: route actions | |

**2. Template mapping.**
- The L29-35 phase table goes to Brain and phases. Its light column goes to Telegraphs.
- L37-60 (flank point, sides, swings) goes to Design › Behaviour, with the numbers in Stats.
- L66-71 and L209 go to Route actions.
- L72-94 Convergence: one Design paragraph ("two cross their streams from one side") plus Implementation.
- L95 "75 points" is cut: points live on `scoring.md`.
- Config goes to Stats. Spawn notes and Level 1 go to Spawning.
- Difficulty goes to Design › Difficulty plus Stats.
- L192, L201 and L205 go to Encounter use.
- No home: L57-60 "Rhythm" (about 1.7 shots/s, measured). Propose Stats rows marked as measured.

**3. Repeated shared rules.**
- L72-94 convergence: `squads.md` › Roles ("Gatling Interceptors cross their streams … at the back never joins") already has the design rule. Keep join range 570, 40°, 3° and sync 0.75.
- L121-123, a third Gatling has no rear rule: `squads.md` L36-37 already says so. Keep it as a Known gaps line.
- L66-71 route stream: `enemy_routes.md`. Already there. Keep 10 / 0.06 / 0.25 and the ±3° jitter.
- L145 and L156, never white: `attack_warnings.md` L46-47. Already there.
- L159-169: "a route Gatling plays as Normal" is already on `difficulty.md`. Keep the lists of tagged and untagged fields. "Easy window 2.53 s": not checked.
- L192-199 Hub idle: `enemy_behaviour.md` › Open Space. Already there. It points at `fighter/ENEMY.md` as a bare path; make it a link (standards §6).
- L201-203: boilerplate. Delete.
- L205-207: `squads.md` › Waiting as a group. Already there. The ESCORT sentence is the shared hangar-child block.

**4. History to remove.**
- L8-9: 2 plans paths, plus "the one deviation", "(t11, below)" and "(t12) is built".
- L205: a plans path in the heading. 3 pointers in all.
- Prose: L60 "(settles the old … question)", L67 "(Phase 15 t11)", L72 "plan §2.6.1", L87 "The epic bound", L101 "Legacy", L106 "(t11)", L121 "epic §2.6.1", L156 "phase 17's scope".
- History headings: L192, L201, L205.

**5. Inbound links.** No anchored links, and none in plans or epics-done.
- Prose pointer: `enemy-roster.md:263` "→ *Convergence fire*". It names a bullet, not a heading, so it survives if the term stays.
- `enemy-roster.md:258` names `GatlingRouteActions`. Extend the known discrepancy row to the roster.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Posts nothing and answers nothing in practice | `global_enemy_ai.md:223`, `squads.md:89` | Encounter use |
| Hub patrol `gatlings` | `encounters.md:172`, `open_space.md:290` | stays there; row 16 says only "an ambient pair" |
| `threat_cost` 3 | `encounters.md:222` | stays there |
| Hazard profile 0.8 / 60 / 0.15, `wreck_chance` 0.2 | roster table | Stats |

**7. Truth check.** Everything checked matches:
- `gatling_interceptor_config.tres`: `max_health` 70, `collision_damage` 20, `max_speed` 260, `turn_rate` 2.0, `preferred_range` 380, `min_flank_range` 220, `swing_in_reach` 300, `spin_up_seconds` 0.25, `sync_wait_max` 0.75, stream 8-12 at 0.09, `round_speed` 240, `round_damage` 4, `accuracy` 0.8, convergence 40 / 3 / 1.5, `engage_seconds` 7.0, `exit_speed` 520, perceive / lose 560 / 900.
- `gatling_interceptor_route_actions.gd` DEFAULTS: 10 / 0.06 / 0.25.

Not checked: StreamPool 36, the 1400 px range, and `min_window_period()` 2.28.

**New candidate:**
- L194 says "IDLE (ring orbit …)", but `gatling_interceptor_config.tres:idle_profile = 1` (LOOP), which L207 also says.

Known row: `GatlingRouteActions` at L67 and L145.

**9. Estimate.** About 160-180 lines and 15k characters. Effort M.
- Risks: keep `test_gatling_convergence.gd`, `test_sector_hub_patrol.gd` and `test_route_actions_guns.gd` exact.
- The verb must stay "Can you leave its lane before the stream?".

## swarm_drone

**1. Size and headings.** 269 lines, 22,982 characters.

| Line | Heading | Content |
|---|---|---|
| L11 | Stats | |
| L24 | Behaviour & Movement | movement, contact, light, score, squad roles, hub idle |
| L80 | State Graph | ASCII, phases |
| L129 | Screening its Carrier (Phase 19 §2.15) | |
| L150 | Config exports | |
| L175 | Difficulty (Phase 16 t4) | per-level table |
| L191 | Spawn notes | |
| L200 | Tests | |
| L207 | Files | |
| L219 | Design checklist | |
| L245 | Encounter lifecycle | |
| L249 | Squad reactions | heading holds a plans path |
| L257 | Carrier hangar child idle | heading holds a plans path |
| L261 | Route dash | |
| L265 | Assault: route actions | |

**2. Template mapping.**
- L24-55 splits into Design › Behaviour (corkscrew, wind-up, lunge, one more pass; flanks pincer, rears circle) and Brain and phases.
- L32-34 go to Telegraphs. L35 "10 points" is cut.
- L56-77 and L245-259 go to Encounter use, with one Design line on how Open Space differs.
- State Graph goes to Brain and phases. The diagram needs a `text` language tag.
- Screening becomes a Design paragraph plus Implementation.
- Config goes to Stats. Difficulty goes to Design › Difficulty plus a per-level Stats table; the table already exists.
- L261 and L265 go to Route actions.
- Everything has a home.

**3. Repeated shared rules.**
- L38-55 roles (only lead or flank attack; the rear circles): `squads.md` › Roles. Already there. Keep 200 / ±70° and ring 260 / 0.55.
- L49-51, the window closes when the lead changes: `squads.md` › The attack window. Already there.
- L56-77 Hub idle: `enemy_behaviour.md` › Open Space and `squads.md` › Waiting as a group. Already there. Keep `idle_radius` 140 and `idle_speed` 0.6.
- L32-34, yellow then white for 0.12 s then red: the rule is on `attack_warnings.md` L41 and L49. Its Stats row L106 holds the element's 0.12 s value. That is a border issue on the system page; keep the value in this ENEMY.md.
- L29-31 explosive contact: `health_and_armour.md` L167. Already there.
- L131 repeats "3 / 6 / 7 / 8 by difficulty, `CarrierConfig`". That is a Carrier value (`carrier/ENEMY.md:305`, `boss_phases.md`). Replace it with a link. The drone's own screening rules are element-specific: keep them.
- L175-189: "route drones stay Normal" is already on `difficulty.md`. The table moves to Stats.
- L245-247: boilerplate. Delete. L257-259: the shared hangar-child block.
- L249-255: `squads.md` already says the Swarm reads the boost. Keep the 3.0 s window.
- L261-263 route dash: `enemy_routes.md` › Dashes and charges, and `attack_warnings.md` (0.15 s). Already there. Keep the four config values.

**4. History to remove.**
- L249 and L257: plans paths in the headings. 2 pointers.
- Prose:
  - L4-5 "Replaces the old Kamikaze Drone … PatrolDrone", L35 "like the Kamikaze".
  - L58-60 "for every test written before this behaviour existed".
  - L127 "Phase 19 §2.15", L136 "(Phase 20; …)", L154 "Kamikaze parity", L167 "(t15 lever)", L241 "phase 17's scope".
- History headings: L129, L175, L245, L249, L257.

**5. Inbound links.** No anchored links. Prose pointers:
- `carrier/ENEMY.md:305` "→ *Screening …*": its target heading will be renamed, so reword it.
- `global_enemy_ai.md:309`, "OVERSHOOT sections": the phase name survives.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Posts BEGIN_ATTACK at WINDUP | `global_enemy_ai.md:220`, `squads.md:145` | Encounter use |
| A Sniper answers a Swarm attack by settling | `squads.md:84` | one interaction row |
| Patrol `swarm`, and the dynamic groups scout, convoy, carrier_escort and strike_group | `encounters.md:169, 197-208` | stays there; row 16 names only two of the groups |
| `threat_cost` 1 | encounters.md | stays there |
| Hazard profile 1.0 / 12 / 0.0, `wreck_chance` 0 | roster | Stats |
| Contact damage authored on the node and re-applied | `assault.md:463` | Implementation |

**7. Truth check.** Everything checked matches:
- `swarm_drone_config.tres`: `max_health` 30, `collision_damage` 30, `max_speed` 220, burst 480 / 0.45, windup 0.4, blast 48 / 15, engage 5.5, exit 320, rear ring 260 / 0.55, flank 200 / 70, idle 140 / 0.6, perceive / lose 380 / 620.
- `swarm_drone_brain.gd`: BURST_COMMIT_LIGHT 0.12, BOOST_REACT_SECONDS 3.0, GUARD_DISTANCE 230.
- Route dash 0.3 / 520 / 1.6 / 0.4.
- The difficulty table matches the `difficulty.md` factors.

Not checked: the 64 px past the edge, and "about 76° over 0.8 s".

**New candidate:**
- L253 says the drone aims at `predicted_position(SWARM_BOOST_LEAD)` (0.6). The code (`swarm_drone_brain.gd:388`) uses the exported `boost_lead`, which `swarm_drone.gd:67` copies from the config, and which difficulty scales (0.36 on Easy). The constant is only the Normal default.

Known row: `SwarmDroneRouteActions` at L215, L236 and L263.

**9. Estimate.** About 190-210 lines and 17k characters. Effort M.
- Risks: keep `test_carrier_hangars.gd`, `test_escort_bait.gd`, `test_encounter_dynamic.gd`, `test_difficulty_small_craft.gd` and `test_route_actions_dash.gd` exact.
- The verb must stay "Can you dodge the lunge twice?".

## razor_drone

**1. Size and headings.** 242 lines, 21,341 characters.

| Line | Heading | Content |
|---|---|---|
| L13 | Stats | includes the hurtbox exception |
| L29 | Behaviour & Movement | |
| L73 | State Graph | |
| L138 | Config exports | |
| L167 | Spawn notes | holds a Tests bullet at L171-172 |
| L176 | Files | |
| L188 | Difficulty | per-level chances inline |
| L196 | Design checklist | |
| L222 | Encounter lifecycle | |
| L226 | Squad reactions | heading holds a plans path |
| L234 | Route dash and pulse | |
| L238 | Assault: route actions | |

**2. Template mapping.**
- L29-53 goes to Design › Behaviour (orbit, reverse, feint, real dash, curve back, pulse after a miss) and Implementation.
- L40-44 go to Telegraphs. L53 "score_value 40" is cut.
- L54-69 and L222-232 go to Encounter use. State Graph goes to Brain and phases, with a `text` tag.
- Config goes to Stats.
- L188-194 go to a per-level Stats table: `fake_chance`, `reverse_chance`.
- L234 and L238 go to Route actions.
- No home: the L22-23 explanation of hurtbox against body. Values go to Stats, the reason to Scene.

**3. Repeated shared rules.**
- L40-44 and L209, "a feint is only yellow": `attack_warnings.md` L41 and L46. Already there. Keep `commit_flash_seconds` 0.12.
- L37-39, contact hurts only in the dash: `health_and_armour.md` L166. Already there.
- L22, it takes a still wreck's contact damage: also in `global_hazards.md:135`. Keep it.
- L54-69 Hub idle: `enemy_behaviour.md` › Open Space. Already there. Keep the idle legs and their values.
- L188-194: `difficulty.md` L74 ("fakes and reverses more often"). Already there. Move the per-level values into Stats.
- L222-224 boilerplate: its regroup and "a squad spreads" text does not even apply to a lone Razor. Delete.
- L226-232: `squads.md` L88. Already there. Keep 4.0 s, 60° and 60 px/s.
- L234-236 route dash: `enemy_routes.md`. Already there. It says "see the Swarm Drone's section"; replace that with a link to `enemy_routes.md`.

**4. History to remove.**
- L8-9: 2 plans paths. L226: a plans path in the heading. 3 pointers in all.
- Prose: L22 "(Phase 17 t11; it was 12.5 / 14.86)", L56-57 "for every test written before …", L122 "(D7)", L220 "DECISIONS Phase 17", "phase 17's scope".
- L103-104 (enum values 0-2, the rest appended): keep only as guidance that the enum is append-only.
- History headings: L222, L226.

**5. Inbound links.** No anchored links. The prose pointer `global_enemy_ai.md:309` ("OVERSHOOT") survives.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Posts BEGIN_ATTACK at WINDUP | `global_enemy_ai.md:221`, `squads.md:145` | Encounter use |
| Patrol `razor` at 1300 | `encounters.md:170`, `open_space.md:299` (the first ring clears its 450 sight) | stays there |
| `threat_cost` 2 | encounters.md | stays there |
| Hazard profile 1.0 / 16 / 0.0, `wreck_chance` 0 | roster | Stats |

Stale outside the file: `enemy-roster.md:296` lists only `dash` as a route action and leaves out `pulse`.

**7. Truth check.** Everything checked matches:
- `razor_drone_config.tres`: `max_health` 25, `collision_damage` 30, orbit 130 / 1.8, reverse 0.35 / 0.25, fake 0.35 / 1.5, feint 360 / 0.45 / 70, windup 0.5, commit 0.12, dash 480 / 0.2, overshoot 120 / 0.9, pulse 10 / 250, engage 9.0, exit 320, perceive / lose 450 / 700.
- `razor_drone.tscn`: hurtbox radius 18.0.
- `DIFFICULTY_VALUES`: fake [0.15, 0.35, 0.45, 0.6], reverse [0.2, 0.35, 0.45, 0.5].
- `razor_drone_brain.gd`: RAZOR_BLIND_WINDOW 4.0, REAR_SECTOR_DEG 60.
- Route actions: PULSE_COUNT 3, PULSE_SPREAD_DEG 12.

Not checked: "about 119 px", and "about 145° in 1.2 s".

No new candidate. Known row: `RazorDroneRouteActions` at L236.

**9. Estimate.** About 170-190 lines and 16k characters. Effort M.
- Risks: keep `test_razor_drone.gd` and `test_route_actions_dash.gd` exact.
- The verb must stay "Is this dash a bluff or real?".
- When "DECISIONS Phase 17" is cut from Known gaps, the accepted 10-damage wreck rule needs its reason in plain words.

## hacker_frigate

**1. Size and headings.** 242 lines, 25,129 characters.

| Line | Heading | Content |
|---|---|---|
| L20 | Stats | body, dish, light, darts, art, hazard |
| L39 | Behaviour | phases, hold arc, cone penalty, break-off, EMP |
| L67 | ### Assault (§2.10) | |
| L79 | ### Hub idle | |
| L88 | ### The Hijack Pulse (§2.11, t9) | field table L121-130, dart tuning L132 |
| L135 | ### On an Assault route | |
| L147 | Measured cone exits (t8, GUT) | |
| L162 | Tests | with ### Test seams |
| L184 | Design checklist | |
| L210 | Variants | |
| L218 | Encounter lifecycle | |
| L222 | Assault: route actions | |
| L228 | Difficulty (Phase 16 t6) | |

**2. Template mapping.**
- L1-10 become the title, the two sentences and Design. L3 is a loose concepts line: make it `**Concepts:**` and add `jamming_and_emp`.
- Stats goes to Stats plus Scene.
- L39-65 go to Design › Behaviour plus Brain and phases.
- L67-77 go to Design › Assault and Open Space plus Implementation. The exit-probe trap (L76-77) goes to Tests.
- L79-86 go to Encounter use. The placement sentence goes to Spawning.
- L88-133 go to Design › Behaviour and Telegraphs, Implementation › Weapons, and Stats.
- L135-143 go to Route actions.
- L147-158 (measured data) go under Tests.
- L228-242 go to Design › Difficulty plus a second Stats table.
- No home: L114-119, a "measured threat" study. Shorten it into Known gaps.
- The file has no Files tree; one needs writing.

**3. Repeated shared rules.**
- L63-65 and L96-97, EMP cancels the charge: `jamming_and_emp.md` › EMP on enemies. The general rule is already there. Keep the element's own case: the telegraph is cancelled, and a pulse ends without its lock.
- L71-74, Assault time limit and DISENGAGE: `enemy_behaviour.md` › Assault L50 ("cancels a warning it has not yet fired, finishes a pulse"). Already there. Keep 9.0 and 300 in Stats.
- L79-85 Hub idle: `enemy_behaviour.md`. Already there. Keep the ring.
- L93-94 and L100, sight is blocked only by asteroids and wrecks, and no claim happens inside a jammer: `jamming_and_emp.md` › Hijacked rockets, items 2-3, and L72. The cover rule is on `wrecks_and_cover.md` L132. Already there.
- L98 and checklist row 9, white for the whole pulse: `attack_warnings.md` L55 and its Stats L108. Already there. The system page holds the element value 1.6 s / `pulse_seconds`; that is a border issue.
- L110-113, the Disruptor lock, and killing the Hacker fizzles its rockets: `jamming_and_emp.md` L141-147. Already there.
- L114 and L119, the hijacked-rocket tuning (380 px/s, 1.6 rad/s, 2.5 s, arm 0.25 s / 60 px, 18 damage): `jamming_and_emp.md` Stats L194-196. Already there; verified in `homing_missile.tscn`. Remove and link.
- L130, L237 and L239, the lock per level: `jamming_and_emp.md` Stats L180-181 and `difficulty.md` L73 (prose). The values belong in the element's second Stats table. `jamming_and_emp` should then link.
- L218-220: boilerplate. Delete. L222-226: boilerplate; keep only the `hijack_pulse` cue text from L135-143.
- L230 "route Hackers stay Normal": already on `difficulty.md`.
- L33 (score 90) and L213 (score 110) belong to `scoring.md` L259-260. Remove.

**4. History to remove.**
- The Build state block L12-16 (5 lines) holds 3 plans paths, on L15 and L16.
- History headings: L67, L88, L147, L218, L228. L184 stays exactly as it is.
- Prose: L5 "IDEAS §6.4", L31 "Phase 17", L35 "plan §2.19", L50 "§18.6", L65 "deviation D2", L86 "(t13)", L93-94 "Ph6 rule … Ph9", L101 "deviation D1", L105 and L112 "t4", L114 "the t9 owner question", L149 "The plan's cone-row procedure", L208 "(Phase 19)".
- L86 names "`open_space.md` → *Patrols*" and "`tests/README.md` → …" in backticks. Make them links.

**5. Inbound links.**
- `docs/game-reference.md:36` → `#variants`. Unchanged: the gate needs `## Variants`.
- `docs/game-reference.md:94`, the `hijack_pulse` row, has no anchor.
- One link in plans: `docs/plans/cmy68mrz002q7pk2xlnkzetnm/3-plan.md:207` (`#variants`).
- None break.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Posts TARGET_MARKED at TELEGRAPH and REPOSITION at BREAK_OFF | `squads.md` L144 and L149, `hacker_frigate_brain.gd:168,178` | Encounter use |
| `threat_cost` 6; only the Disruptor's 7 is in the doc | config, `encounters.md` L180 and L225 | Stats |
| Level 1: `PlanetApproach/W12_42_0s/HackerFrigate`, cue at its stop, route ends about 11 s after it appears | `assault_levels.md` L434-435, `enemy-roster.md` L633 | Spawning |
| Trap: the Disruptor `.tscn` reassigns `config` after `_init()`; a test must `privatise_config()` before writing | `global_enemy_ai.md` L475 | Variants or Tests |

The hub leash of 2400 stays on `encounters.md`; link it.

**7. Truth check.** Everything checked matches:
- `hacker_frigate_config.tres`: `max_health` 120, `max_speed` 230, `preferred_range` 720, `assault_preferred_range` 520, `min_range` 420, `break_exit_margin` 120, `engage_seconds` 9.0, perceive / lose 760 / 1600, `pulse_trigger_range` 870, `hijack_range` 650, `max_claims_per_pulse` 3, `pulse_telegraph` / `pulse_seconds` 0.9 / 1.6, `pulse_period` 6-8, `assault_pulses_per_life` 1, `wreck_chance` 0.4.
- `hacker_frigate_config.gd`: `DIFFICULTY_VALUES pulse_lock_seconds` = [0, 0, 0, 1.0], and the floor `pulse_telegraph` 0.6.
- The difficulty table matches the factors.
- `hijack_pulse.gd`: speed 900, `claim_radius` 16. `hijack_pulse.tscn`: lifetime 1.6 s / 1400 px.
- DartPool 4. Hull radius 40.
- The Disruptor `.tres` differs only in `max_health` 130, `score_value` 110, `pulse_lock_seconds` 1.5 and `threat_cost` 7.

Not checked: the sprite's 36 × 90, and the measured exit times. No new candidate.

**8. Special: the hijack pulse.**
- Code:
  - `assault/scenes/projectiles/hijack_pulse/hijack_pulse.{gd,tscn}` (`class_name HijackPulse`).
  - Pooled by `DartPool` in `hacker_frigate.tscn` and `hacker_disruptor.tscn`.
  - Fired only by `HackerFrigate.fire_dart()`, called from `hacker_frigate_brain.gd` and `hacker_frigate_route_actions.gd`.
  - The rocket's side: the `hijack_*` exports of `homing_missile.gd`, and `global/components/seeking_ordnance.gd`.
  - `EventBus.player_ordnance_hijacked` is emitted, but nothing connects to it (`global_hazards.md` L120).
- Who fires it: no other element. The Disruptor shares the root script, and `global_hazards.md` L124 says "Its one claimer is the Hacker Frigate's HijackPulse dart".
- Where its facts are now:
  - In this file: L6-7, L88-133 (trigger, charge, darts, claim, cap, lifetime, look, lock, kill, threat study, field table, tuning), L137-143 (the route version) and L167-172 (tests).
  - `jamming_and_emp.md` › Hijacked rockets, L128-147: the player rule, how a hijacked rocket ends, the Barrage exception and the lock. Its Stats L180-181 and L194-197 point back to the Hacker for the darts.
  - `global_hazards.md` L124: the code contract.
  - `assault.md` L229-231: the folder entry, saying "its flight and claim are in the Hacker Frigate document".
  - `global.md` L335: the amber trail.
  - `projectiles.md` L75 and L123: one bullet shoots it down; the darts stop with their owner.
- **Recommendation: a section of `hacker_frigate/ENEMY.md`, not a family page.**
  - It has one firer, and its variant shares the script.
  - The player rules already have a home (`jamming_and_emp`), and so does the code contract (`global_hazards`).
  - The dart's own values are few: 900, 16, 1.6 s / 1400 px, plus range, cap and times. They fit the Hacker's Stats with the Setting `hijack_pulse.tscn` / `.gd`.
  - `assault.md` L231, `jamming_and_emp` L197 and the index row L94 already point to the Hacker.
  - A family page would mostly restate `jamming_and_emp`.
  - Caveat: `documentation.md` §2 ("an element with its own scene folder has its document in that folder"; weapon families go under `projectiles/`) needs one added sentence, for example: "a projectile fired by exactly one enemy family is a section of that enemy's document".
  - Placement: Design (behaviour and telegraph, no class names), Implementation › Weapons "Hijack pulse", and Stats rows. The L114-119 study becomes one Known gaps line.
- **Variant paragraph (L212-216).** It names `hacker_disruptor` in backticks with its folder, and gives the config, fin, HP, threat, lock and "placed nowhere".
  - `Its question is "Can you interrupt it before your abilities lock?"` is present and equals `enemy-roster.md` L43.
  - Missing: "keeps 1.5 s at every level" (now at L239-240) and the `privatise_config()` trap.
  - Remove: "score 110".

**9. Estimate.** About 180-200 lines and 19k characters. Effort L, because of the hijack placement decision and the §2 sentence.
- Risks: keep the checklist heading, the verb, `## Variants` with the backticked name, and the question.
- Keep the bare names exact: `test_ph9_sprites.gd`, `tests/helpers/ph9_exit_keys.gd`, `test_sector_hub_patrol.gd`.
- The file names no invented route-action class.

## twin_laser_drone

**1. Size and headings.** 223 lines, 23,223 characters.

| Line | Heading | Content |
|---|---|---|
| L17 | Stats | |
| L36 | The rig: `TwinLaserPair` | code |
| L51 | Behaviour (Attack A) | |
| L74 | Attack B: launched by a Laser Tender (t13) | |
| L85 | Hub idle (t14; plan §2.14) | |
| L103 | Assault (R8.18) | |
| L120 | On an Assault route | |
| L134 | Spawning | |
| L143 | Counterplay (IDEAS §6.10) | |
| L152 | Design checklist | |
| L178 | Gates | tests and a trap |
| L195 | Files | |
| L207 | Assault: route actions | |
| L213 | Difficulty (Phase 16 t6) | |

**2. Template mapping.**
- The rig goes to Brain and phases. L51-72 go to Design › Behaviour and Telegraphs plus Implementation.
- Attack B goes to Design ("launched by a Laser Tender") plus Implementation.
- Hub idle goes to Encounter use; its radius inequality goes to Tests.
- Assault goes to Design › Assault and Open Space; the measured exit goes to Tests.
- On an Assault route and L207 go to Route actions. Spawning keeps its section. Counterplay goes to Design › Counterplay.
- Gates goes to Tests. Files keeps its section.
- Difficulty goes to Design plus a second Stats table.
- Everything has a home.

**3. Repeated shared rules.**
- L39-40 and L150, the owner group (the beam never hurts its own pair or tender): BEAMS.md owner contract and `projectiles.md` L40 and L61. Already there. Keep one sentence and a link.
- L72, EMP releases the pair: `jamming_and_emp.md` L99. Already there. "Drone A frees the beam" is element-specific: keep it in Implementation.
- L145-146, the "§2.3 twin row" fairness rule: **missing on BEAMS.md**, whose fairness rules list only static, sweep, lance and rehit. Add the row `(L/2)/v_c + R ≤ telegraph + standoff/advance_speed` there, or keep it here without the plan reference.
- L25, L93, L131, L166 and L170, the lens goes yellow, red, off: `attack_warnings.md` (Red lists the Twin-Laser Drones; L50-52). Already there.
- L87-99 hub idle: `enemy_behaviour.md` › Open Space and `encounters.md` L42 and L59-62 (the pair's own rules). Already there. Keep the ring and the recall.
- L110-114, one attack per life: `enemy_behaviour.md` L49. Already there. Keep the deferral bound.
- L148, a well's drift or a wreck strains the line: `hazards.md` L122 and `wrecks_and_cover`. Already there.
- L207-211 boilerplate and L215 "stay Normal": delete. L28 "score 30": remove.
- It correctly has no Encounter lifecycle block, because the pair keeps its own rules.

**4. History to remove.**
- The Build state block L7-13 (7 lines) holds 2 plans paths, on L12-13. L11 and L13 give relative paths in backticks; make them links.
- History headings: L74, L85, L103, L143, L213.
- Prose: L4 "IDEAS §6.10, Attack A", L32 "plan §2.21", L47-48 "§2.12's five", L70 and L116 "(t14)", L72 "(Phase 9 t5)", L87 "the Ph7 convention", L145 "§2.3", L181 "(R8.24)", L187.

**5. Inbound links.** None anchored, and none in plans. None break.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| `threat_cost` 3 | config, `encounters.md` L179 and L222 | Stats |
| It is in `UNIT_NOTICE_EXEMPT_SCENES` | `open_space.md` L379 | Encounter use |
| The director adopts the launched drones through orphan capture | `open_space.md` L383 | Encounter use |
| Level 1: `TwinLaserDroneA`/`B` at midpoint ∓210, one template body, cues added by hand | `assault_levels.md` L402 and L406 | Spawning (partly at L141) |

**7. Truth check.** Everything checked matches:
- `twin_laser_drone_config.tres`: `max_health` 30, `max_speed` 300, `advance_speed` 240, `exit_speed` 420, `rig_length` 420, `length_tolerance` 16, `strain_seconds` 0.15, `standoff` 260, `overshoot` 200, `form_timeout` 3.0, `attack_period` 4-6, `engage_seconds` 8.0, perceive / lose 650 / 1500, `idle_radius` 140.
- `twin_laser_pair.gd`: FRAME_TURN_RATE PI/2.
- `twin_beam.tscn`: `telegraph_seconds` 0.8, `fade_seconds` 0.15, `ignite_grace` 0.1, `damage` 12, `rehit_interval` 0.55.

Not checked: the measured exit of 5.37 / 5.83 s. No new candidate.

**8. Special: what duplicates BEAMS.md.**
- L22: damage 12, re-hit 0.55.
- L59: telegraph 0.8, a yellow line on the exact path.
- L62: `ignite_grace` 0.1.
- L66: strain is non-lethal and flickers.
- L128: fade 0.15.
- L150: who it hurts.
- Link all of these to BEAMS.md. BEAMS.md also owns registering the laser wall as a hazard; this doc does not restate it.

**9. Estimate.** About 170-185 lines and 18k characters. Effort M.
- Replace the class name at L169.
- Keep `test_route_actions_twin.gd`, `test_twin_laser_drones.gd`, `test_enemy_beams.gd` and `tests/helpers/ph8_exit_keys.gd` exact.
- Convert this file together with laser_tender (see below).
- Known row: `TwinLaserDroneRouteActions` at L169.

## laser_tender

**1. Size and headings.** 220 lines, 21,827 characters.

| Line | Heading | Content |
|---|---|---|
| L18 | Stats | |
| L36 | Behaviour | |
| L50 | ### Hub idle (t14; plan §2.14) | |
| L63 | ### `launch_pair(…)` (the Ph10 / Ph11 seam) | |
| L72 | ### Attack B points (…) | |
| L82 | ### The launched wall | |
| L96 | Assault | |
| L113 | On an Assault route | |
| L127 | Spawning | |
| L134 | Counterplay (IDEAS §6.10) | |
| L141 | Design checklist | |
| L167 | Gates | |
| L189 | Files | |
| L199 | Encounter lifecycle | |
| L203 | Assault: route actions | |
| L209 | Difficulty (Phase 16 t6) | |

**2. Template mapping.**
- L38-48 go to Design › Behaviour plus Brain and phases. L50-61 go to Encounter use. L63-70 go to Weapons.
- L72-80 go to Design (where the wall lands) plus Implementation.
- **L82-92 duplicates twin_laser_drone "Attack B" L74-83.** Keep one copy, in the twin doc, which owns the rig.
- L96-109 go to Design › Assault and Open Space plus Tests.
- L113-125 go to Route actions, including the script-cycle trap at L124-125. Spawning and Counterplay keep their sections.
- Gates goes to Tests. Files keeps its section.
- L199-207 shrink to links. Difficulty goes to Design plus Stats.

**3. Repeated shared rules.**
- L45, EMP drops a launch: `jamming_and_emp.md` L99. Already there. Keep the DISENGAGE detail.
- L43, sight before launch: `enemy_behaviour.md` L62 and `wrecks_and_cover.md` L132. Already there.
- L50-57 hub idle: `enemy_behaviour.md`. Already there. Keep the recall of the pair.
- L101-104, one launch per life: `enemy_behaviour.md` L48. Already there.
- L120-121 and L130, its drones stay after the tender: `enemy_routes.md` L95. Already there.
- L27 and L55, cradle light and notice blink: `attack_warnings.md` (yellow wind-ups on doors and bays). Already there.
- L67 and L162, its pair's beam never hurts it: BEAMS.md and `projectiles.md` L61. Already there.
- L199-207 boilerplate and L211 "stay Normal": delete. L30 "score 120": remove.

**4. History to remove.**
- The Build state block L9-14 (6 lines) holds 2 plans paths, on L13.
- History headings: L50, L63, L134, L199, L209.
- Prose: L5 "IDEAS §6.10, Attack B", L32 "plan §2.21", L45 "(Phase 9 t5)", L47-48, L69 "a logged deviation from §2.13", L80, L90 and L171 "(R8.24)", L91, L105, L107, L109 "t12's rule", L138, L179, L182 "Ph8 probe".
- No invented class: L113 names the file.

**5. Inbound links.** None anchored. None break.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| `threat_cost` 4 | `encounters.md` L178 and L223 | Stats |
| Level 1: `RouteLaunchPath`s `LaunchA` / `LaunchB` and the `launch_pair` cue added by hand | `assault_levels.md` L406 | Spawning |
| Lint L15 `launch_outlives_ship` does not apply to the tender | `assault_levels.md` L290 | Route actions |

**7. Truth check.** Everything checked matches:
- `laser_tender_config.tres`: `max_health` 160, `max_speed` 200, `exit_speed` 380, `preferred_range` 650, `launch_telegraph` 0.6, `launch_speed` 520, `launch_max_seconds` 1.4, `lead_time_max` 1.5, `rearm_seconds` 7.0, `assault_wall_lead` 180, `dock_radius` 72, perceive / lose 700 / 1600, `engage_seconds` 10.0, `wreck_chance` 0.35.
- `laser_tender.tscn`: CradleL / CradleR at (∓24, -15).
- `laser_tender_route_actions.gd`: `beam_on` 1.0, `beam_off` 4.0.
- The difficulty table matches the factors.

Not checked: the measured exit of 3.82 s, and the V angles. No new candidate.

**8. Special: what duplicates BEAMS.md.** Little. L91, L136 and L155 give the wall's 0.8 s line (`twin_beam.tscn` `telegraph_seconds`), and L67 and L162 the owner set. The real duplication is with `twin_laser_drone/ENEMY.md`.

**9. Estimate.** About 160-175 lines and 16-17k characters. Effort M.
- Risk: removing the duplicated launched-wall text needs this file and the twin doc converted together.
- Keep `test_laser_tender.gd`, `test_route_actions_twin.gd`, `test_layout_lint.gd` and `test_sector_hub_patrol.gd` exact.

## defense_turret

**1. Size and headings.** 247 lines, 27,235 characters.

| Line | Heading | Content |
|---|---|---|
| L15 | Stats | |
| L29 | Mounts | 12-row table L33-46, art L48, energy torpedo L50 |
| L54 | Behaviour | root, mounts, traverse, owner group, power, groups, jammer link, EMP, brain, mount cycle, sight, every mount kind, Assault, death |
| L145 | Difficulty: the gun mounts (Phase 16 t7) | |
| L164 | Config exports (`DefenseTurretConfig`) | |
| L180 | Spawn notes | |
| L189 | Files | tests inside, L217-219 |
| L223 | Design checklist | |

**2. Template mapping.**
- Stats and Config go to Stats. The Mounts table goes to Stats as a mount table, with the Setting being the mount scene's export, plus one Design line per mount kind.
- L56-139 go to Scene, Brain and Weapons. Design › Behaviour and Telegraphs need new player-facing prose: scan, notice, turn, fire, and the droop when it loses power.
- L140 (Assault drift) goes to Design › Assault and Open Space.
- Difficulty goes to Design plus a second Stats table. Spawn notes go to Spawning. Files splits into Files and Tests.
- There are no route actions; checklist row 12 says so. Drop that template section.
- L50 (the torpedo) has no home here; see item 8.

**3. Repeated shared rules.**
- L31, L91-92, L97-101, L132 and L138: each gun checks its own sight, and the rocket battery and torpedo fire past cover. Owner: `wrecks_and_cover.md` L132-135. Already there. Keep `line_clear` and `LINE_REFRESH_TICKS` in Implementation.
- L131, the swap to a guided rocket (not on Easy): `wrecks_and_cover.md` L146 and `difficulty.md` L70-71. Already there. Keep `swaps_blocked_dumb` as a Setting.
- L80-83, the jammer link factors 0.9 / 0.75 / 0.7 / 0.65 and the 2 s stun: `jamming_and_emp.md` › The turret link. The factors belong to the tower (`jamming_structure_config.gd`, `jamming_structure/ENEMY.md` L26-30). Remove them and link.
- L84-85 EMP: `jamming_and_emp.md` L92 and L97. Already there.
- L93, L121-122, L128-129 and row 9, the lights, the line as lock cue, white for the lance: `attack_warnings.md` L41 and L50-52. Already there.
- L69-70, L117 and L138, the owner group: BEAMS.md and `projectiles.md` L61. Already there.
- L150-155 restate the shared factors (×1.3 / ×0.8 / ×0.75, ×1.3 / ×0.85 / ×0.8). Replace them with the lever name and the resulting values per mount.
  - `lead_blend` 0.3 / 0.6 / 0.75 is the accuracy formula.
  - `swaps_blocked_dumb` [off, on, on, on] is the element's own.
  - L162 `notice_time` 0.42 / 0.3 / 0.24 / 0.21 is correct.
- L25 and L141 "score 60": remove. L20 and L172, contact 0: `health_and_armour.md` L164. Already there.
- L79, the group stagger of 0.3 s: owned by `turret_group/STRUCTURE.md` L38. Link it.
- L56-139 largely restate `assault.md` L272-288 "Turrets and the turret mount" (classes, MountSlots, pools, owner group, mount enums, builder, rocket pools). Keep the mount values and traps; trim the code text to links.

**4. History to remove.**
- The Build state block L8-11 (4 lines) holds 2 plans paths, on L11.
- History heading: L145. L164 holds a class name, which is fine in Implementation.
- Prose: L4 "Phase 8", L62 "Ph10 t3", L64 "bit-identical to Ph8", L77 "(t9)", L80 "(Phase 20)", L106 "t8", L130 "Phase 5", L131 and L141 "Phase 19", L153 and L155 "Phase 20 t11", L162 "(Phase 16 t8)", L176 "(Phase 10)", L183 "(t18, t19)", L184.

**5. Inbound links.** None anchored. None break. Plain links come from the enemy template (which cites this file as a good example), `assault.md` L270 and `enemy-roster.md`.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| `threat_cost` 3 | `encounters.md` L222 | Stats |
| TurretMount signals `round_fired(projectile)` and `phase_changed`, and the gate `test_gun_line_of_sight.gd`; neither appears in the doc | `assault.md` L279-280 | Weapons and Tests |
| The energy torpedo (TORPEDO_TUBE: 3 s of steering, 120 Health, ≤ 10 s) | `dreadnought/ENEMY.md` L188 and L211, duplicating turret L45 and L50 | see item 8 |

`enemy-roster.md` L537 (the `jammed_pair` wave) agrees with L185.

**7. Truth check.** Everything checked matches:
- `defense_turret_config.tres`: `max_health` 90, `collision_damage` 0, perceive / lose 900 / 1100, `notice_time` 0.3, `assault_drift_speed` 60, `threat_cost` 3.
- `burst_cannon_mount.tscn`: charge 0.4, burst 4 × 0.12, speed 300, `turn_rate` 2.0, `fire_range` 700, `lead_blend` 0.6, `cooldown_seconds` 2.2.
- `rocket_battery_mount.tscn`: salvo 2 × 0.35, range 900, cooldown 5.5.
- `pulse_ring_mount.tscn`: trigger 300, cooldown 3.5. `lance_mount.tscn`: range 1100, cooldown 4.0. `sweep_beam_mount.tscn`: range 400, cooldown 3.5.
- `torpedo_tube_mount.tscn`: charge 1.0, cooldown 7.0.
- `sweep_beam.tscn`: 100°, 0.8727 rad/s, 2.0 s. `beam.tscn`: 0.9 / 1.2. `energy_ring.tscn`: radius 280, 2 × 45°, 0.8.
- `energy_torpedo.tscn`: Health 120, steer 3.0, blast 72 / 25, `max_time` 10.

Not checked: the pool size of 12, and the value of `link_shock_seconds`. No new candidate.

**8. Special: what duplicates BEAMS.md.**
- L40 and L123: the beam cannon's 0.9 s line and 1.2 s lit.
- L41 and L124: the lance, 1.0 s with the last 0.5 s committed, 24 damage, one hit.
- L42 and L126-127: the sweep, 100° in 2.0 s. **Missing on BEAMS.md:** export rows for `sweep_arc_deg` and `sweep_rate`.
- L46 and L137: the pulse ring, 2 × 45° gaps, reach 280, 0.8 s circle.
- L117-118: the owner set.
- L121-122 and L158: these are never tuned, because the fairness rules read the scene values.
- Keep the mount ranges and cooldowns here; link the beam and ring numbers.
- **Torpedo:** L45 and L50 carry the whole energy torpedo, an `enemy_ordnance` scene. No placed turret uses TORPEDO_TUBE (L36). `assault.md` L223 already puts the torpedo in `dreadnought/ENEMY.md`. Proposed home: the Dreadnought's doc, or a future ordnance family page. This is an open placement question.

**9. Estimate.** About 200-220 lines and 22-24k characters. Effort L.
- The mount table also serves the large ships. Decide before converting: keep it here, which is where `assault.md` points, or give the mounts a family page of their own.
- The template names this file as a good example, so reshaping it changes the example.
- Keep `test_turret_mount_variants.gd`, `test_turret_mount_traverse.gd`, `test_jammer_link.gd`, `test_difficulty_weapons.gd`, `test_difficulty_heavies.gd`, `test_turret_group.gd` and `tests/helpers/fixture_turret_mount.gd` exact.

## mine_layer

**1. Size and headings.** 182 lines, 21,442 characters.

| Line | Heading | Content |
|---|---|---|
| L10 | Stats | |
| L24 | Behaviour | phases, player frame, line geometry, lead and fence, clamp, LAY, BREAK_OFF, caps, tail drop, DISENGAGE, hub idle, seams |
| L76 | Mines | |
| L88 | Art, hatch and wake | |
| L102 | Placement | |
| L110 | Gates | |
| L122 | Design checklist | |
| L148 | Encounter lifecycle | |
| L152 | Squad reactions | heading holds a plans path |
| L159 | Idle profile | heading holds a plans path |
| L163 | Assault: route actions | |
| L169 | Difficulty | 4-field table |

**2. Template mapping.**
- Behaviour goes to Design › Behaviour (prose) plus Brain and phases, including the L26-74 seams.
- Mines L78-85 go to Weapons. L86 goes to Route actions.
- Art and hatch go to Telegraphs plus Scene. Placement goes to Spawning. Gates goes to Tests.
- L148-161 go to Encounter use. Difficulty goes to Design plus Stats.
- No home: L92-93, the PixelLab candidate story. That is history; drop it.
- **There is no Files tree.** One must be written, including `mine_wake.gd` and `mine_layer_route_actions.gd`.

**3. Repeated shared rules.**
- L148-150: boilerplate. Delete.
- L61-67 hub idle ("LAY is never interrupted"): `enemy_behaviour.md` › Open Space. Already there. Keep `idle_radius` 160 and the 1362 / 1415.8 inequality.
- L152-157: `squads.md` ("the Mine Layer plans a new line"). Already there. Keep the gating by phase.
- L159-161: the idle-profile mechanism sentence is the shared block (also missile, ram, sniper); its code is in `global_enemy_ai.md` L252. Keep FIGURE_EIGHT.
- L163-167 boilerplate and L169-171 "stay Normal": delete.
- L104 and L118, no Mine Layer in an `ENEMIES_CLEARED` section: MINES.md L68, `waves_and_layouts.md` L136 and the roster. Keep one line in Spawning.
- Row 9 colours: `attack_warnings.md` (red). Already there. "Yellow before each drop" is the element's own.

**4. History to remove.**
- No Build state block. L152 and L159: plans paths in the headings (2).
- Prose: L27 "(plan §2.12, built in t11)", L61 "(Open Space, t12)", L74 "t12 adds", L86 "(Phase 15 t14)", L112-114 "t10 / t11 / t13 / t12", L146 "phase 17's scope".
- History headings: L148, L152, L159, L169.

**5. Inbound links.** None anchored. None break.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Default mine mix: proximity 50 %, chain 20 %, pulse 15 %, homing 15 %, drifting and EMP 0; the doc names the `w_*` fields with no values | `enemy-roster.md` L516 | Stats |
| Authoring rule: "a moving action (bomber, mine layer) hangs on a hold-0 stop" | `assault_levels.md` L358 | Route actions |
| Posts REPOSITION at BREAK_OFF | `global_enemy_ai.md` L221, `squads.md` L149 | Encounter use |
| Hub frame cost of about 1.8 ms | minefield `HAZARD.md` L62 | stays there |

The hub patrol, its leash and TYPE_CAPS stay on `encounters.md`.

**7. Truth check.** Everything checked matches:
- `mine_layer_config.tres`: `max_health` 140, `collision_damage` 25, `wreck_chance` 0.35, `idle_profile` 2 (FIGURE_EIGHT).
- `mine_layer_config.gd`: `max_speed` 240, `lay_speed` 170, `exit_speed` 300, `pass_length` 600, `mine_step` 100, `mines_per_pass` 6, `max_live_mines` 18 / `assault_max_live_mines` 8, `assault_mine_life` 9.0, `open_space_mine_backstop` 240, `hatch_seconds` 0.25, `tail_range` 280.
- The levers reproduce every cell of the L173-178 table.
- `mine_layer.tscn`: pools 20 / 6 / 5 / 5, hull radius 40.

No new candidate. A naming slip: L82 writes `arm_delay` and `eject_time`, but the settings are `mine_arm_delay` and `mine_eject_time`.

**8. Special: what duplicates MINES.md.**
- L82-83, trigger, warning and blast belong to the variant scene, and a pulse mine has a blast of 8: MINES.md L40 and L43.
- L54-55, `retire()` fades with no blast: MINES.md L56.
- L85, it joins the group `enemies`: MINES.md L51.
- L79, mines outlive the layer: MINES.md and `projectiles.md`.
- L86, the `ordnance_tail` of 9.45 reuses MINES.md's 0.25 and 0.2. Keep the result and link the inputs.
- Keep: the pools, the proximity fallback, the eject formula, no stacking within `trigger_radius + 40`, the caps, and the Open Space life with its 240 s backstop.
- Bombs and torpedo: none. The Bomber is only cross-referenced (L28, L35, L59, L61).

**9. Estimate.** About 150-170 lines, with about 35 Stats rows. Effort M.
- Risks: 21 bare test names (all exist).
- The verb must stay "Can you remember where it is unsafe?".

## support_ship

**1. Size and headings.** 215 lines, 21,248 characters.

| Line | Heading | Content |
|---|---|---|
| L15 | Stats | |
| L29 | Behaviour | brain, ward choice, retarget, follow, disengage, repair, projection, clear line, Ram pairing, escort, route, death |
| L95 | Config exports | |
| L104 | Spawn notes | |
| L112 | Files | |
| L126 | Tests | long, one entry per test |
| L148 | Design checklist | |
| L174 | Encounter lifecycle | |
| L178 | Squad reactions | heading holds a plans path |
| L193 | Idle profile | heading holds a plans path |
| L197 | Assault: route actions | |
| L203 | Difficulty | |

**2. Template mapping.**
- Behaviour goes to Design › Behaviour and Counterplay plus Brain and phases. L82-90 go to Route actions.
- Config goes to Stats. Spawn notes go to Spawning. Files and Tests keep their sections.
- L134-144, what each test holds: condense it, or move it to `tests/README.md`.
- L10-11 (`EnemyShield`, `repair()`, `accept_tow()`) go to Implementation.

**3. Repeated shared rules.**
- L174-176: boilerplate. Delete.
- L32 hub idle: `enemy_behaviour.md`. Already there. Keep the 940 inequality. Also keep "RETURNING interrupts anything, an ESCORT included": an exception to "finishes what it started".
- L178-191: `squads.md` ("Damage and retreat are read by the Support Ship"). Already there. Keep `DAMAGED_WARD_FRACTION` 0.75 and `damaged_ward_hold`.
- L33-40, a ward no other Support Ship has claimed: `squads.md` L39 points here. Keep it.
- L58-72, a clear line for repair and shield: `wrecks_and_cover.md` L124. Already there. Keep the 0.5 s grace.
- L73-74, the shield absorbs nothing while its ward has plates: `health_and_armour.md` L134. Already there.
- L57 and row 13, no StateLight: `attack_warnings.md` L66. Already there.
- Row 10, a kill breaks the formation: `squads.md` L91. Already there.
- L193-195 ESCORT idle: `squads.md` L105. Already there in brief. Keep `idle_escort_radius` and `idle_host_period`.
- L205 "stay Normal": delete. L25 and L91 "score 60": remove.

**4. History to remove.**
- The Build state block L6-11 (6 lines) holds:
  - L8: a plans path and an epics-done REPORT path;
  - L9: a `docs/ideas/…/DECISIONS.md` path.
- L178 and L193: plans paths in the headings. Pointers: 3 plans, 1 epics-done, 1 ideas.
- Prose: t10-t17 at L6-7, L23 "Phase 17", L32 "(t15…)", L33, L41, L46, L58, L63, L73, L75 (task keys), L69 "(Phase 19 t3)", L82 "(Phase 15 t15)", L97-100 "plan §2.11 table … t10 reads … t15", L129-131, L191 "Phase 14 t8".
- History headings: L174, L178, L193, L203.

**5. Inbound links.** None anchored. None break. `squads.md` L39 links the page without an anchor.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| **Shield regen delay, regen and reboot 3.0 / 1.5 / 4.0** (`shield_regen_delay`, `shield_regen_seconds`, `shield_reboot_seconds`); repair values at L204 | only in `health_and_armour.md` Stats L212 | Stats; the system page should then link |
| No hub export of its own: it takes the Ram's anchor; patrol `ram_support` | `open_space.md` L298, `encounters.md` L175 | Encounter use |
| Level 1 pairing with the ram pair and triple | `assault_levels.md` L430 | Spawning, or a link |

**7. Truth check.** Everything checked matches:
- `support_ship_config.tres`: `max_health` 55, `max_speed` 270, `follow_distance` 150, `beam_range` 380, `repair_period` 1.5, `repair_fraction` 0.06, `repair_budget` 150, `shield_capacity` 40, `shield_arc_deg` 110 / 90, `escort_hp_ratio` 0.35, `escort_max_seconds` 4.0, `engage_seconds` 9.0, `exit_speed` 300, `idle_profile` 5 (ESCORT).
- `support_ship_config.gd`: `route_ward_seconds` 5.0, `idle_escort_radius` 220.
- `support_ship_brain.gd`: `DAMAGED_WARD_FRACTION` 0.75.
- The difficulty values match. `RouteActions.live_spawn()` exists (`route_actions.gd` L247).

**New candidate:**
- L32 describes IDLE as "a slow `idle_radius` ring orbit", but `support_ship_config.tres:idle_profile = 5` (ESCORT), which L195 also says.

**9. Estimate.** About 160-180 lines. Effort M. Risks: 16 bare test names (all exist).

## missile_corvette

**1. Size and headings.** 210 lines, 21,015 characters.

| Line | Heading | Content |
|---|---|---|
| L14 | Stats | |
| L27 | Behaviour | phases, hub idle, approach, arc, cone, kind choice, blocked line, jammer, telegraph, salvo, disengage, tow, launcher API, pools, route, escort bait |
| L72 | Config exports | |
| L86 | Spawn notes | |
| L95 | Files | |
| L110 | Tests | trap at L127-128 |
| L132 | Design checklist | |
| L158 | Encounter lifecycle | |
| L162 | Squad reactions | heading holds a plans path |
| L169 | Idle profile | heading holds a plans path |
| L173 | Assault: route actions | |
| L179 | Difficulty | the corvette table, then a rocket table |

**2. Template mapping.**
- Behaviour goes to Design (Behaviour, Telegraphs, and Counterplay for the escort bait at L64-68) plus Brain and Weapons. L62 goes to Route actions.
- Config goes to Stats.
- L127-128, the trap "let the brain make its start-up draws first", goes to Tests or `tests/README.md`.

**3. Repeated shared rules.**
- L42-44 and L206-207, a blocked line or a jammer, and Easy: `wrecks_and_cover.md` L138-146, `difficulty.md` L70-71 and `jamming_and_emp.md` L73. Already there. Keep `swaps_blocked_dumb`.
- L64-68 escort bait: `projectiles.md` › friendly fire (L55-58) owns the rule and points back here. Keep the distances (hits at 50 px, misses at 250 px).
- Row 9 and L146, never white: `attack_warnings.md` L47. Already there.
- L52-54, a started salvo finishes: `enemy_behaviour.md` L48. Already there. Keep the 1.14 s bound.
- L162-167: `squads.md` L76-77. Already there. Keep `boost_salvo_cooldown`.
- L169-171: the shared idle-profile sentence. Keep LOOP.
- L158-160 and L173-177 boilerplate, and L181 "stay Normal": delete.
- L196-209, the rocket table: rocket values belong to ROCKETS.md. ROCKETS.md L83 already has the Pursuit `turn_rate` per level (1.2 / 1.6 / 1.76 / 1.76) and its ceilings. **Missing on ROCKETS.md:** the Cluster and Warhead turn rates per level (0.525 / 0.7 / 0.805 / 0.84 and 0.45 / 0.6 / 0.69 / 0.72) and `lead_max` per level.
- L63 "score 70": remove.

**4. History to remove.**
- The Build state block L6-10 holds:
  - L7: a plans path;
  - L8: a plans path and an epics-done path;
  - L9: a `docs/ideas/` path.
- L162 and L169: plans paths in the headings. Pointers: 4 plans, 1 epics-done, 1 ideas.
- Prose: t7-t17 at L6-7, L32 "(t15…)", L42 "(Phase 19)", L44 "(Phase 9)", L62 "(Phase 15 t14)", L64 "(IDEAS §6.1)", L82 "(Open Space, t15)", L156 "phase 17's scope", L189 and L204 "(Phase 20 t11)", L196 "(t7)".
- History headings: L158, L162, L169, L179.

**5. Inbound links.** None anchored. None break.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| `wreck_chance` 0.5, medium, `explosive_wreck_chance` 0.5; hazard 0.7 / 80 / 0.4 | `wrecks_and_cover.md` L41, roster L716 | Stats |
| Hub patrol at 1900, 315°, leash 2300, threat 5 | `encounters.md` L176, `open_space.md` L292 | Encounter use (link) |
| Posts BEGIN_ATTACK at TELEGRAPH | `global_enemy_ai.md` L221, `squads.md` L145 | Encounter use |
| Level 1 at 12.0, 40.0 and 85.0 s | `assault_levels.md` L132 and L429 | stays there |

**7. Truth check.** Everything checked matches:
- `missile_corvette_config.tres`: `max_health` 160, `collision_damage` 30, `max_speed` 210, `preferred_range` 620 / 460, `min_range` 380, `launch_cone_deg` 45, `salvo_telegraph` 0.7, `salvo_gap` 0.22, `salvo_period` 4.0-5.0, `engage_seconds` 7.0, `exit_speed` 280, `perceive_radius` 720, `idle_profile` 1 (LOOP).
- `missile_corvette_config.gd`: `boost_salvo_cooldown` 1.0, the floor `salvo_telegraph` 0.5, `swaps_blocked_dumb` [F, T, T, T].
- The table matches the factors. `missile_corvette.tscn`: pools 3 / 6 / 3 / 4, tubes at (±18, 30).

Not checked: the 6 / 6 / 6 / 6 pool growth on Hard and Very Hard, and the `ordnance_tail` of 7 s. No new candidate.

**8. Bombs and torpedo:** none.

**9. Estimate.** About 150-170 lines once the rocket table has moved. Effort M.
- Risks: 21 bare test names (all exist).
- Moving the rocket table needs an edit to ROCKETS.md in the same change.

Known row: `MissileCorvetteRouteActions` at L102, unbackticked, in the Files tree.

## ram_corvette

**1. Size and headings.** 224 lines, 20,822 characters.

| Line | Heading | Content |
|---|---|---|
| L15 | Stats | |
| L29 | Armour | plates, deflection, deferred exposure, homing point, modules, debris |
| L62 | Behaviour | phases, well station, line-up, wind-up, charge, wide turn, stagger, exposed, expiry, contact, routes |
| L119 | Difficulty (Phase 16 t5) | |
| L137 | Hub idle (t19) | |
| L152 | Spawn notes | |
| L157 | Tests | |
| L171 | Files | |
| L182 | Design checklist | |
| L208 | Encounter lifecycle | |
| L212 | Idle profile | heading holds a plans path |
| L216 | Route charge | |
| L220 | Assault: route actions | |

**2. Template mapping.**
- Armour goes to Design (counterplay: open the plates) plus Scene and signals.
- Behaviour goes to Design › Behaviour and Telegraphs plus Implementation.
- Route charge and L220 go to Route actions. Hub idle goes to Encounter use.
- Everything has a home.

**3. Repeated shared rules.**
- L29-50, the armour rule (a refused shot is not used up, direct emitters are refused, the shove): `health_and_armour.md` L105, L111-115, L148 and L168. Already there. Keep the plate geometry (0° and ±100°, the capsules, the 27 px against 23 px reach).
- `health_and_armour.md` L205, "Plates of a Ram Corvette | three of 50 | `plate_health`": an element value on a system page. The system page should link instead.
- L52-56 Debris Charge: `wrecks_and_cover.md` L102-103 has the rule. The fragment numbers are in `wreck/HAZARD.md` L21, its owner (spin 6 appears only there). Link it.
- L73-88 well station: `hazards.md` L121-122. Already there. The mechanics are the element's own.
- L92-96 and row 9 colours: `attack_warnings.md` L41. Already there.
- L105-107 and L148, it finishes its charge: `enemy_behaviour.md` L49. Already there.
- L137-150 hub idle: `enemy_behaviour.md`. Already there. Keep the 1226 inequality.
- L121 and L133 "stay Normal": delete.
- L212-214: the shared idle-profile sentence. Keep BURSTS / ENGINE_TEST.
- L115 "score 35": remove.
- No squad section. `squads.md` L145 already lists its BEGIN_ATTACK at WIND_UP.

**4. History to remove.**
- The Build state block L6-11 holds:
  - L9: 2 plans paths;
  - L10: a plans path;
  - L11: "Known gaps: see" an epics-done REPORT.
- L212: a plans path in the heading. Pointers: 4 plans, 1 epics-done.
- Prose: L22 "500 until t22, raised as a pre-approved lever for Cloud Descent's deadline", L24 "Phase 17", L52 "(Phase 6 t15)", L65 "so t16's values hold", L73 "(Phase 6 t16)", L146 "§2.10 inequality", L162 "The t17 rows", L206 "phase 17's scope", L218 "§20's".
- History headings: L119, L137, L208, L212.

**5. Inbound links.** None anchored. None break.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Per-difficulty layout: on Easy the third ram passes without charging; on Very Hard a second ram flies beside the 15.5 s one | `assault_levels.md` L479 and L484 | Spawning (link) |
| Patrol `ram_support` (1700, 225°, leash 2100, threat 7) | `encounters.md` L175, `open_space.md` L291 | Encounter use (link) |
| Hazard 0.5 / 60 / 0.5, wreck 0.5 medium | roster L716 | Stats |
| "Grazes a minefield at 68-114 px" (measured) | minefield `HAZARD.md` L45 | stays there |

**7. Truth check.** Everything checked matches:
- `ram_corvette_config.tres`: `max_health` 120, `plate_health` 50, `collision_damage` 50, `exposed_collision_damage` 60, `armor_shove_speed` 260, `cruise_speed` 280 / 340, `charge_speed` 620 / 700, `exit_speed` 560, `engage_seconds` 4.0, `wind_up_seconds` 0.65, `overshoot` 220, `charge_max_time` 1.45, `stagger_seconds` 0.4, `idle_profile` 3 (BURSTS), `idle_burst_preset` 1.
- The floors: `wind_up_seconds` 0.625, `line_up_cap` 0.42. The L125-129 table matches.
- `ram_corvette.tscn`: radius 34, PlateLeft at -100°.

Not checked: the Sniper Shot's 40 damage at L20.

**New candidate:**
- L218 says "Ram stays immune to EMP". In code only `global/ship_modules/emp_blast_module.gd:_IMMUNE_CLASSES` lists `RamCorvette`. An EMP zone or an EMP mine (`EmpPulse`) has no Ram exception, so it stuns the Ram, as `jamming_and_emp.md` L119-120 says.
- L49 is right but incomplete.
- Related undecided row: `docs/discrepancies.md:72` (whether the immunity should hold against zones and mines). The conversion should narrow the wording to "the EMP Blast" and link that row.

Doc errors to fix in the conversion:
- The Files tree (L173-180) leaves out `ram_corvette_route_actions.gd`.
- Known row: `RamCorvetteRouteActions` at L218.

**8. Bombs and torpedo:** none.

**9. Estimate.** About 170-190 lines. Effort M.
- Risks: 12 bare test names (all exist).
- The verb must stay "Can you open the armour, then sidestep?".

## sniper

**1. Size and headings.** 200 lines, 19,423 characters.

| Line | Heading | Content |
|---|---|---|
| L15 | Stats | |
| L28 | Behaviour & Movement | mover, rail round, trail, aim line, route, death |
| L39 | State Graph | ASCII; H3s ENTER, SETTLE, AIM / LOCK, FIRE, BREAK_CONTACT, RELOCATE, firing point, cover |
| L84 | Config exports (added by t13; …) | partial |
| L102 | Difficulty (Phase 16 t5) | |
| L121 | Hub idle (t19) | |
| L133 | Spawn notes | |
| L137 | Tests | |
| L143 | Files | |
| L155 | Design checklist | |
| L181 | Encounter lifecycle | |
| L185 | Squad reactions | heading holds a plans path |
| L192 | Idle profile | heading holds a plans path |
| L196 | Assault: route actions | |

**2. Template mapping.**
- State Graph and the phase H3s go to Brain and phases. The player's view of the cycle goes to Design › Behaviour and Telegraphs.
- The firing-point choice and cover go to Brain and phases, with their numbers in Stats.
- L34 goes to Route actions. The ASCII diagram needs a `text` tag.

**3. Repeated shared rules.**
- L79-80 cover: `wrecks_and_cover.md` L120 and L132. Already there. Keep the claim, the peek and the hysteresis.
- L77 sight: `enemy_behaviour.md` › Sight L62. Already there.
- L33, L59 and row 9 colours: `attack_warnings.md` L41 (the lock is white). Already there.
  - Optional addition to `attack_warnings.md` › Other signs: the aim line (dim red, then near-white) and the Very Hard decoy line (dim orange).
- L48 and L131, it waits for its shot: `enemy_behaviour.md` L49. Already there.
- L104 "stay Normal": delete. `difficulty.md` L75-76 summarises the decoy and the extra candidates. The table moves to Stats.
- L185-190: `squads.md` L75. Already there.
- L192-194: the shared idle-profile sentence. Keep BURSTS / PERCH.
- L121-131 hub idle: `enemy_behaviour.md`. Already there. Keep the 1200 inequality.
- L31-32, the rail round and trail (2200, 28, 4 s / 2400 px): `enemy_bullet/ROUNDS.md` L35-39, L48 and L66 own the round. Keep `rail_speed` and `rail_damage` as Sniper settings and link ROUNDS.md.
- L22 and L35 "score 50": remove.

**4. History to remove.**
- The Build state block L6-11 holds:
  - L10: 2 plans paths;
  - L11: "Known gaps: see" an epics-done REPORT.
- L185 and L192: plans paths in the headings. Pointers: 4 plans, 1 epics-done.
- Prose: L22 "it used to be hardcoded in `_ready()`", L23 "Phase 17", L34 "(Phase 15 t13)", L53 "the t12 `nearest_firing_point()`", L129 "§2.10 inequality".
- History headings: L79, L84, L102, L121, L181, L185, L192.

**5. Inbound links.** None anchored. None break.

**6. Facts living elsewhere.**

| Fact | Where it is now | Proposed home |
|---|---|---|
| Patrol at 1700, 135°, leash 2100, threat 4; TYPE_CAPS 2 | `encounters.md` L173 and L258, `open_space.md` L291 | Encounter use (link) |
| Level 1 `sniper_corner_shot`, a `rail_shot` at each of two stops; L477: on Easy the first volley is one shot | `assault_levels.md` L414 and L477 | Spawning (link) |
| Route stop must be aim + lock + 0.4 s | `assault_levels.md` L357 | Route actions |
| Hazard 1.0 / 90 / 0.1, wreck 0.3 small | roster L716 | Stats |
| Posts TARGET_MARKED at LOCK (claims 2) and REPOSITION at BREAK_CONTACT | `global_enemy_ai.md` L219, `squads.md` L144 and L149 | Encounter use |

**7. Truth check.** Everything checked matches:
- `sniper_config.tres`: `max_health` 60, `collision_damage` 20, perceive / lose 700 / 1300, `idle_profile` 3, `idle_burst_preset` 0 (PERCH).
- `sniper_config.gd`: `max_speed` 320, `relocate_speed` 260, `preferred_range` 900 ± 100, `assault_preferred_range` 680, `fire_margin` 96, `aim_seconds` 1.3, `lock_seconds` 0.5, `rail_speed` 2200, `rail_damage` 28, `engage_seconds` 9.0, `decoy_seconds` 0.6.
- `DIFFICULTY_VALUES`:
  - `min_bearing_change` 45 / 45 / 50 / 60;
  - `random_candidates` 3 / 3 / 4 / 5;
  - `seed_jitter` 15 / 15 / 20 / 25;
  - `decoy_telegraph` on Very Hard only.
- With the floor `aim_seconds` 1.0, the L108-114 table matches.
- `sniper.tscn`: RailPool 2. `sniper_telegraph.gd`: MIN_LENGTH 900.

No new candidate.

Doc errors to fix in the conversion:
- The Files tree (L145-153) leaves out `sniper_route_actions.gd`.
- Known row: `SniperRouteActions` at L34.

**8. Bombs and torpedo:** none.

**9. Estimate.** About 150-170 lines, with about 30 Stats rows. Effort M.
- Risks: 11 bare test names (all exist).
- The verb must stay "Can you break the line before it locks?".
