# Audit: enemy documents, batch A (12 files)

Read-only audit made 2026-12-29 at commit dcde76d7, against `docs/standards/documentation.md` §3, 4, 7, 8, 9 and the
templates `enemy.md` / `boss.md`.

**Summary.** The 12 files hold 2,467 lines and about 260 KB. Four are big: carrier 468 lines, dreadnought 441,
space_fortress 362 and heavy_gunship 326; bomber and jamming_structure are about 168 each, and the other six are 63–114.

- **Shape.** None of the 12 has the target shape yet: no `**Status:**` line, no `**Concepts:**` line except jamming_structure's
  line 3, and no Stats table with a Setting column. Four take the boss template (carrier, dreadnought, space_fortress,
  heavy_gunship); the other eight take the enemy template.
- **Build state.** 6 lines are labelled "Build state": in bomber, jamming_structure, power_source, shield_generator,
  heavy_emplacement and laser_emitter. Two more build-state blocks carry no such label: dreadnought 9–17 and
  space_fortress 14–18.
- **History pointers.** 41 mentions of `docs/plans/` sit on about 31 lines, and there are 2 of `docs/epics-done/` (bomber).
  - The mentions per file: carrier 13, gunship 6, fortress 5, bomber 5, dreadnought 4, power_source 2, jamming 2, and 1
    each in salvage, shield_generator, emplacement and laser_emitter.
  - Every file has `(IDEAS §43)` in its checklist heading, which the gate requires and which must stay. Every file except
    bonus_drone also has history in other headings or in prose.
- **Inbound anchored links.** 4 will break: `docs/game/systems/destructible_parts.md:148–151`, one per boss/gunship, all
  `#parts-modules-enemymodules-modularhull-beside-them`. The 4 links to `jamming_structure/ENEMY.md#variants` survive, but
  should be retargeted to `#stats` once the values move. There is 1 anchored link in plans/epics-done.
- **New discrepancy candidates: 8.** Carrier 0, dreadnought 1, fortress 1, gunship 2 (both in other docs), bomber 3 and
  laser_emitter 1 (a fence warning of 0.9 s against 0.8 in `twin_beam.tscn`).
- **Known discrepancy rows.**
  - `spin_rate`: still at space_fortress line 170.
  - No file in this batch names a `*RouteActions` class; they name `*_route_actions.gd` files, which exist.
- **Facts living elsewhere: about 59.** 38 for the five big files, 21 for the seven small ones. The recurring ones:
  - `threat_cost` is set for 11 of the 12 (the Bonus Drone's is 0 by default) and appears in none of the ENEMY.md files.
  - EMP answers of the structures are only on `jamming_and_emp.md`.
  - Hub coordinates are only on `open_space.md`.
- **New page.** The bombs and torpedo need a new family page; its draft is in the section after bomber.
- **Risks.**
  - Two `### Parts` headings in each boss doc give duplicate anchors.
  - The unit test pins that `sector_jammer` asks no question of its own.
  - Every `test_*.gd` name in the text must survive the stale-name sweep. All of them exist today, and none of the 12 files
    contains a `res://` path.

---

## carrier

`assault/scenes/enemies/carrier/ENEMY.md`. Boss template.

**1. Size and headings.** 468 lines, 56,082 chars. Two headings carry code names and ten carry history. H2s:
- L16 Stats: hull, contact, score, wreck, body, speed, hazards. Rows 28–30 are rules, not numbers.
- L33 Parts (`Modules/*`, …): parts table, wreck sparks, armoured hull, core.
- L58 Phase ladder (Phase 18 t5, plan …): 4-rung table, bubbles, `phase_snapshot`.
- L85 Behaviour (`CarrierBrain`, `enum Phase`, …): state diagram, SCREEN/PANIC/CROSS, engine loss, EMP, tow/ward.
- L112 Hazards and wells (Phase 19 t7, …): mass, push out of a well, `STATION_KEEP`.
- L129 Weapons (t7, §2.7): weapon table, pools, attack gate, ring victims, `core_exposed`, lights, EMP, death.
- L172 Side beam (Phase 18 t6, …): clock, side, arc, Assault floor, turn cap, Very Hard answer.
- L197 Overload and the final ram (Phase 18 t10, …): ram step table, ram rules. Also three bolded blocks that belong
  elsewhere: Bullet density L223 and Difficulty L227–249 (three blocks).
- L251 Art (t9, §2.10): texture table.
- L273 Hangars (Phase 10 t8, …): door cycle, schedule table, children, screen, emergency deployment.
- L322 On an Assault route: route ticking, action table, cue rules.
- L369 Spawn notes: builder, world-anchored x, level 1 cues.
- L384 Design checklist (IDEAS §43): the 17 rows and Known gaps.
- L411 Tests: rules for a new test.
- L422 Files: file tree and gate test list.
- L440 Squad reactions (Phase 14 t8, plan …): support tempo, FORMATION_BROKEN.
- L452 Its escorts can be baited (Phase 20, …): Missile Corvette bait.
- L460 Idle escort and docking (Phase 14 t13, …): dock API.
- L464 Assault: route actions: a stub duplicating L322.

There are no H3s, no Status line, no two-sentence summary, no Concepts line and no "On this page" line.

**2. Template (boss).** Where each part goes:

| Lines | Goes to |
|---|---|
| L1–8 (Role/Fantasy) | title, Status, the two-sentence summary, Design › Behaviour |
| L10–12 | the plan pointers are deleted; the hub draw, anchor and footprint go to Implementation › Placement |
| L16–31 | Stats, with a Setting column added. Rows 28–30 become Design prose plus links |
| L33–56 | Design › Parts (words); Stats › Parts (Part \| Role \| Health \| Starts \| Setting = `EnemyModule.max_health` in `carrier.tscn`); Implementation › Part nodes (positions, hurtboxes, `deflects_hit`, `homing_point`) |
| L58–81 | Design › Phase ladder; the thresholds and factors to Stats; Implementation › Phase driver |
| L85–110 | Design › Behaviour (no state names); Implementation › Brain and phases (states, EMP, `accepts_tow`/`accepts_ward`) |
| L112–127 | one line in Behaviour; Stats (0.2 effect, 140 margin, `STATION_KEEP` 250); Implementation |
| L129–170 | Design › Behaviour/Telegraphs; Stats (weapon values, with the mount scene's field as the Setting); Implementation › Weapons (pools, attack gate, `bind_weapons`) |
| L172–195 | Design › Behaviour/Telegraphs/Counterplay, Stats, Implementation |
| L197–221 | Design › Phase ladder/Counterplay, Stats, Implementation (`_panicking()`, `mover.halt()`) |
| L223–225 | Implementation › Tests |
| L227–249 | Design › Difficulty (words) and a per-level Stats table |
| L273–320 | Design › Escorts, Stats, Implementation › Reinforcement bays |
| L322–367 and L464–468 | Implementation › Route actions |
| L369–382 | Implementation › Spawning and Placement |
| L411–438 | Implementation › Tests and Files |
| L440–450 and L460–462 | Implementation › Encounter use |
| L452–458 | one Counterplay line |

No home in the template:
- Art (L251–271): likely Implementation › Scene or Files.
- The "Described duration" column of the route action table (numbers outside Stats).
- The bullet-density measurements.

Missing, with the content scattered elsewhere:
- Design › Telegraphs, Counterplay, "Assault and Open Space" and Difficulty.
- Boss Design › Death (bits in L55–56, L23, L170, L301).
- Boss Implementation › Placement (bits in L12, L374–382).

**3. Repeated shared rules.** Every target page was opened.
- L28 hull reach and "a blast is paid by the nearest part": already on hazards.md L80 ("too big to be judged by their
  centre") and destructible_parts.md L164. Keep only "its own exhaust never burns it".
- L29 beams and rings on the hull: already on destructible_parts.md L164 and projectiles.md L91.
- L30 HullCrusher: already on wrecks_and_cover.md L107–115, including "in Assault the Carrier has no ram".
- L48–51 armoured hull refuses hits: already on health_and_armour.md L119 and L168. The code mechanics are already on
  global_combat.md L94/L400.
- L53–56 core is the ship: already on destructible_parts.md L75, L86.
- L58–81 phase ladder: already on boss_phases.md L54 (summary) and L162–164 (thresholds and settings). The six
  `phase_snapshot` aspects are already on global_combat.md L230. Keep the element's own rung effects.
- L71–73 bubbles: already on health_and_armour.md L137–138 and the L215 comparison row (90, 3.0/2.0/5.0). Whether that page
  states that beam and nova bypass the shields: not checked.
- L109–110 never towed, repaired or warded: already on health_and_armour.md L97; `can_be_repaired()` false is on
  global_enemy_ai.md L343.
- L133 and L245 rockets go round cover, not on Easy: the line-of-sight rule is on wrecks_and_cover.md L133. "Not on Easy"
  on difficulty.md: not checked.
- L139 dumb rockets at a player in a lit jammer: already on jamming_and_emp.md L73.
- L139 and L457 own rockets pass through the own hull: already on projectiles.md L59 and destructible_parts.md L53.
- L153–156 ring victims and friendly fire: who-can-hit-whom is owned by projectiles.md. Whether the ring-specific line is
  there: not checked. Do not keep it in the element doc.
- L162–165 light colours: attack_warnings.md L39–42 already lists the Carrier for red, white (ram) and orange
  (overloaded core). Keep only which event lights what. Drop L284 "yellow there means doors opening": the door wind-up is on
  the yellow row.
- L168–169 EMP silences everything: element-specific, keep it in Implementation.
- L197–221 ram: already on boss_phases.md L94–111 (rules) and L194–208 (the ram table, with every Carrier value and its
  setting). Keep only the Carrier-only facts: the leash end, `ram_min_length` and the panic phase test.
- L199–200 exhaust: already on boss_phases.md L125 and in the L210–216 wake table.
- L227–249 difficulty:
  - The factors are on difficulty.md Stats L120–123.
  - The per-level values are the element's own and stay as a Stats table.
  - difficulty.md L63–65 already mentions the attack cap, the screen and the Very Hard answer.
  - "A route Carrier stays Normal" is already on enemy_routes.md.
- L233, L248 what is never tuned: element-specific, keep.
- L273–320 hangars: already on boss_phases.md L66–82 (rules), L183–184 (launch rows) and L186–192 (cap, door, boost,
  linger). Escort scoring is already on scoring.md L74–76.
- L322–367 route: already on enemy_routes.md L93 (escorts vanish, the layout is checked) and L138 (0.8 s). The cue
  mechanics are already on assault_routes.md L93–94.
- L440–450 squad reactions: in words, already on squads.md L87, L95, L150. The values `supported_launch_scale` 0.6 and
  `supported_cap_bonus` 1 are missing on the page; they are element-specific and go to Stats.
- L452–458 bait: already on projectiles.md L55–58.
- L460–462 docking: already on squads.md L105; the mechanics are on global_enemy_ai.md L248–257.
- L95–98 band and leash: element-specific, keep. The perceive and lose ranges are on enemy_behaviour.md L127 and
  encounters.md L182.

**4. History to remove.**
- No Build state block.
- Plans pointers on 9 lines (13 mentions): L10, L11, L58, L112, L172 (×2), L197 (×2), L440, L452, L460.
- History in headings: L58, L112, L129, L172, L197, L251, L273, L440, L452, L460. L384 "(IDEAS §43)" must stay; the gate
  checks it.
- History in prose:
  - L10–12, the whole block.
  - L28 "Phase 19", L29 "Phase 19 t17", L30 "Phase 19 t12", L41 "Phase 18 t6", L42 "t8".
  - L79 "IDEAS §25".
  - L132 "the Ph8 turret rule"; L133 "Phase 19 … Phase 20 t11"; L139 "Phase 19", "Phase 18"; L140; L147.
  - L155–156 "Ph8 friendly fire, owner choice 8", "Phase 19 t17"; L162 "§2.9".
  - L189 "Phase 20 t8"; L223 "Phase 18 t7"; L227, L231, L235 Difficulty headers; L243; L245 "Phase 20 t11".
  - L270 "widened in t9"; L284 "owner choice 4"; L304 "Phase 19 §2.15".
  - L409 "Phase 17's scope"; L438; L446 "the hangars are today's".
  - L450 "rows after \"Phase 14 t8\"" quotes a marker in the test file. Reword it; do not just cut it.
  - L462 "Ph10 t8's 'children never dock' stands".

**5. Inbound links.**
- One anchored link outside plans/epics-done: `docs/game/systems/destructible_parts.md:149` →
  `#parts-modules-enemymodules-modularhull-beside-them`. **It will break**: the doc gets `### Parts` twice (Design and
  Stats), so the anchors become `#parts` / `#parts-1`. The link means per-part health, so point it at Stats › Parts.
- Anchored links in plans/epics-done: 0.
- Unanchored mentions of heading names:
  - global_combat.md:275 "ENEMY.md → *Hangars*" goes stale if the heading becomes "Escorts" or "Reinforcement bays".
  - The internal `[Files](#files)` at L413 changes with the heading.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| assault_levels.md:277 (lint L2 `no_pop_in`) | A Carrier needs a 140 + 16 px edge margin (rectangle half-size) | Implementation › Spawning |
| assault_levels.md:491–492 | In level 1 a turret pair's pulse ring can reach the hull for about 10 s and cost the parts it crosses 12 HP (a play-check item) | Known gaps, or keep it on assault_levels |
| assault_levels.md:392, 418 | Level 1's Carrier holds at view (750, 120) on `carrier_hold`; ENEMY.md L374 gives only "a 13 s hold" | Placement, linking assault_levels |
| encounters.md:182, 228, 258 | `threat_cost` 16 (`carrier_config.tres`); `TYPE_CAPS` one live Carrier. ENEMY.md L458 has only the `carrier_missiles` threat 21 | A Stats row for `threat_cost`; the caps stay on encounters.md |
| enemy_behaviour.md:127 and config | `perceive_radius` 1100, `notice_time` 0.6, `idle_radius` 220, `idle_speed` 0.12 are not in ENEMY.md (only `lose_radius` 1800 at L395) | Stats |
| enemy-roster.md:388 | The reason for "never in ENEMIES_CLEARED": its rockets outlive it. Missing at L371 | Spawning |

open_space.md:294 and :325 (anchor prefix 3400, `derelict_site`) are already on encounters.md L110; nothing to move.
global_enemy_ai.md:248 (dock HOLD 2–4 s, `DOCK_REACH` 12) holds shared values, which stay there.

**7. Truth check.** Every value checked against `carrier_config.tres`, `carrier.tscn` and the mount scenes matches.
- Config:
  - Hull and contact: `max_health` 600, `score_value` 600, `collision_damage` 15, ContactProfile `shove_speed` 220.
  - Wreck and hazards: `wreck_chance` 0.75; `hazard_avoidance`/`hazard_margin`/`hazard_resistance` 1.0/140/0.8.
  - Movement: `max_speed` 70, `acceleration`/`braking` 40, `max_turn_rate` 0.35, `assault_cross_speed` 90,
    `assault_max_speed` 110.
  - Phase ladder and shields: `underway_count` 2, `core_exposure_count` 3, `overload_ratio` 0.4, `shield_capacity` 90.
  - Weapon ranges and side beam: `pulse_trigger_range` 340, `missile_min_range` 450, `side_beam_period` 9.0,
    `side_beam_telegraph` 1.2.
  - Ram and hangars: `ram_damage` 35, `ram_speed` 560, `guard_seconds` 6.0, `launch_period` 9.0, `hangar_live_cap` 3,
    `carrier_live_cap` 6.
  - Squad tempo: `supported_launch_scale` 0.6, `supported_cap_bonus` 1.
- Scene: body 176 × 280.
  - Engines 180 HP at (±56, −116).
  - Guns 160 HP at (±64, 40).
  - Hangars 220 HP at (±60, −56), box 64 × 56.
  - Core 600 HP, 56 × 56.
  - Traverse overrides 70 / 60 / 150.
- Mount scenes:
  - `carrier_side_beam.tscn`: active 2.5, fade 0.15, length 900, half-width 12, tip grace 24, damage 14, rehit 0.55.
  - `carrier_pulse_ring.tscn`: telegraph 1.0, speed 360, radius 420, gap 50°, damage 14; the gap spin is
    `energy_ring.gd` `gap_spin_deg` 30.
  - Burst 4 / 2.2 / 700; heavy cannon 2 / 220 / 0.7 / 3.2 / 900; rapid pulse 10 / 340 / 0.3 / 2.6 / 760.
- Difficulty L231–243 matches the factors on difficulty.md L120–123 and the config's `DIFFICULTY_LEVERS`/`FLOORS`/`VALUES`
  (`max_concurrent_attacks` [1,2,3,3], `guard_seconds` [3,6,7,8], `side_beam_answer` [f,f,f,t]).
- Code constants: `Carrier.ESCORT_LINGER` 1.0, `CarrierBrain.STATION_KEEP` 250.
- Hub anchor: 3400 at −112.5°, arithmetic checked.
- Not checked: "0.07 s apart" and "53 px/s at its core" (L27), the level 1 route speeds and cue times (L374–380), the
  measured density numbers.
- **Mismatches in the doc: none. New discrepancy candidates: 0.** A stale code comment, not a doc discrepancy: the
  `carrier_config.gd` header L3 says the hazard profile is "0.5 / 120 / 1.0", but the `.tres` sets 1.0 / 140 / 0.8.
- Known rows: the doc names the file `carrier_route_actions.gd` (it exists), not a `*RouteActions` class. `spin_rate`
  does not apply.

**8. Special (boss).** Template parts missing today:
- Design › Death: assemble it from L55–56, L23 (wreck 0.75, two hull pieces), L170 and L301 (escorts die unpaid, 1.0 s
  linger). boss_phases.md L134 already says it "dies like an ordinary ship".
- Escorts: present as Hangars.
- Stats › Parts: needs a Setting column.
- Implementation › Placement: the hub from L12, level 1 from L374–382, linking assault_levels.

Parts that duplicate shared pages: the ram rules and table (boss_phases.md#the-ram); escort scoring, linger and caps
(boss_phases.md L183–192); core-is-ship and part reach (destructible_parts.md).

**9. Estimate.** About 360–400 lines (40–46 KB): Stats grows while Design shrinks. Effort **L**. Risks:
- 21 `test_*.gd` names plus `tests/helpers/difficulty_inequalities.gd` appear in the text. All exist; a rename trips the
  stale check.
- Design must lose every state and class name: SCREEN, PANIC, `RAM_*`, `CarrierHangars`.
- The anchor fix at destructible_parts.md:149.
- The Art table and the route-action duration column have no home.
- Keep the L450 test-row pointer without its history wording.

---

## dreadnought

`assault/scenes/enemies/dreadnought/ENEMY.md`. Boss template.

**1. Size and headings.** 441 lines, 53,347 chars. H1 "Dreadnought — the hunting boss you dismantle in any order you
like". Before the first H2: `**Role:**`/`**Fantasy / threat:**` (3–7), a `Plan:` block (9–10) and `**Built so far:**`
(12–17). H2s:
- Stats (21): hull, axes, HP, contact, score, wreck, hazards, mover, death, EMP, blast/beam reach, crushing.
- Parts (`Modules/*`, …) (40): part table with id, role, centre, hurtbox, HP and bubble; the bubble; the gain/cost table
  (62–67).
- Armour, homing and the duck-typed answers (69).
- Two phase tracks (plan §2.1) (77): two drivers, visuals per phase, attack cap, `phase_snapshot()`.
- Death (101): the death sequence order and the wreck.
- Movement (t7, plan §2.7) (108): Open Space hunt, jets, return, engine-loss table, steering round danger, herding, the
  Assault stadium, known Assault limits.
- Weapons (t8, plan §2.8) (177): mount table, broadsides, warning light, torpedo bow-chaser, per-part gate, when it fires,
  cooldown cuts, own fire, a Difficulty paragraph (244–252).
- Engine wake (t9, …) (254), The critical ram (t10, …) (270), Interceptors from a wrecked weapon (t11, …) (306).
- Measured Assault density (t12, …) (319): test measurements.
- Hub placement (t14, …) (331): draw 22, ring, reach, builder.
- Brain (DreadnoughtBrain) (343): phase enum and the API, listed task by task.
- Art (t13, plan §2.13) (355): sprites and chunks.
- Design checklist (IDEAS §43) (376), Tests (402).

**2. Template: boss.** Where the current sections go:
- Design:
  - Behaviour ← Movement 115–166, in words.
  - Telegraphs ← 92, 197–199, 286–290, 188.
  - Counterplay ← 120–121, 62–67, 284–285 ("that long turn is the way to deny the ram").
  - Assault and Open Space ← 161–175.
  - Difficulty ← 244–252, without numbers.
  - Parts ← 62–67. Phase ladder ← 77–95. Escorts ← 306–317. Death ← 101–106.
- Stats ← 21–38 plus every number now in prose. Stats › Parts ← 45–54.
- Implementation:
  - Part nodes ← 42–43, 56–60. Phase driver ← 79–99. Weapons ← 179–242. Reinforcement bays ← 308–317.
  - Placement ← 331–341, 168–175. Brain and phases ← 343–353. Tests ← 402–441. Scene/Files ← 355–374.

What has no template home, and what to do with it:
- Measured Assault density (319–329): one Tests bullet.
- The task-by-task API history (349–351): drop it.
- The movement maths (143–145, 204–210): Implementation, or cut.
- Files: the doc has no `## Files` section; the template needs one.

Boss-template gaps:
- No Status (should be `Implemented — placed in no level`), no two-sentence summary, no Concepts, no On this page.
- No Design Telegraphs, Counterplay or Difficulty in words.
- The Parts table has no Starts or Setting column. The fields are `torpedo_tube_health`, `missile_rack_health`,
  `broadside_health` (both broadsides), `shield_generator_health`, `core_health`, `engine_health` (both engines); all parts
  start open.
- Escorts and Death are written as code, not as what the player sees.
- Placement is split across 3, 168–175 and 331–341, and lacks the `own_allowlist` rule.
- No single Stats table: movement, weapon, ram and wake numbers are spread through the prose of 108–304.

**3. Repeated shared rules.** Every page below was checked.
- 31, 35 (blasts measured from the hull, the nearest open part pays): already on hazards.md *Big ships* 78–86.
- 36 (other ships' beams and rings hit the crossed part): already on destructible_parts.md 57–58.
- 37 HullCrusher: already on wrecks_and_cover.md 107–115.
- 34 (EMP × 0.4, nothing while dying): already on jamming_and_emp.md 101–102 and its Stats 182 (`emp_factor` 40 %). The value
  stays in this doc's Stats.
- 42–43 (no locks, `hull_share` 0): already on destructible_parts.md Stats 138–143. "No locks" is element-specific; keep.
- 58–60 bubble 120 / 3.0 / 4.0 / 6.0: already on health_and_armour.md 140 and Stats 217. Keep the values in Stats.
- 60, 92, 197, 288 and row 9 at 390 (SHIELDED cyan, VENTING orange, CHARGING yellow, COMMIT white): already on
  attack_warnings.md 39–43, 67–68. Remove the colour words.
- 71–75 (armoured hull, own rockets hurt parts once armed): already on health_and_armour.md 119, projectiles.md 91–99 and
  destructible_parts.md 54.
- 77–87 two tracks, rungs and triggers: already on boss_phases.md 47, 56 and Stats 168–170. The visuals per rung (89–92) and
  the attack cap (94–95) are element-specific; keep.
- 101–106 death sequence and wreck: already on boss_phases.md *When a boss dies* 128–137, Stats 225 and wrecks_and_cover.md
  78–81.
- 147–153 (turns round hazards, never slides): already on hazards.md 115. The clearances in px are element-specific.
- 155–159 herding: on no system page (difficulty.md 66 says only "never herds on Easy"). Element-specific; keep.
- 244–252 factors: already on difficulty.md Stats 117–124. The per-level values (`broadside_cooldown_seconds`,
  `ram_wind_up_seconds` floor 1.0, `ram_cooldown`/`jets_cooldown`, the lead trio, `herds`, both caps) go in a second Stats
  table.
- 254–268 wake: already on boss_phases.md *The exhaust wake* 115–126 and Stats 212–219.
- 270–304 ram: already on boss_phases.md *The ram* 92–113 and Stats 194–210. Keep the element-specific parts: the LINE_UP cap
  reason, the Assault edge-limit circle, RECOVER turning before it moves.
- 306–317 escorts (caps 6/4, door 0.8, hold 0.6): already on boss_phases.md 61–90 and Stats 182–191. Keep the Mouth
  positions and the Gatling payload.
- 131, 338 ("Ph13/Ph14 own encounters"): already on encounters.md 57–62; see the discrepancy candidate in 7.
- 333–339 ring 4800 and bearing 135: already on encounters.md Stats 184 and open_space.md 277–279, 296. Keep only the
  setting names in Placement.

**4. History to remove.**
- 3 ("Phase 12's boss"). 9–10, the Plan block with 2 `docs/plans/` paths. 12–17, "Built so far": t6…t15 and 2 more plans
  paths.
- 31 "IDEAS §18.6".
- Headings 77, 108, 177, 254, 270, 306, 319, 331, 355. Heading 376 "IDEAS §43" stays (the gate needs it).
- Prose:
  - 37, 266, 275 (Phase 18/19 t12, t9, t8); 64–67 (t7–t11); 97 (IDEAS §25); 155 (Phase 19 t13, Phase 20 t11).
  - 190 (IDEAS §24); 197, 288 (Phase 20 t4); 211; 219 ("Turn-taking (t8)"); 239; 244 (Phase 16 t8).
  - 284–285 ("not the plan's 5.5 … the plan sized it"); 316, 321, 324 (Ph11); 327 ("The plan's sanity figures").
  - 341 ("the old text of the module page said"); 346; 347–351 (t6–t10 adds); 359 ("Ph10 t9 / Ph11 t9 route").
  - 400 ("Phase 17's scope"); Tests 416–441 (t7–t13, Phase 19/20).
- Totals: 0 lines labelled "Build state", but 9–17 is an 8-line build-state block. 4 `docs/plans/` pointers (lines 9, 10,
  13, 14). 0 `docs/epics-done/`.

**5. Inbound anchored links.**
- `docs/game/systems/destructible_parts.md:151` → `#parts-modules-enemymodules-modularhull-beside-them`. **Will break**:
  `### Parts` twice gives `#parts`/`#parts-1`. Point it at Stats › Parts.
- No other anchored links in the repo. plans/epics-done: 0.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| encounters.md 184, 229 | `threat_cost` 30 (`dreadnought_config.tres`) | Stats |
| boss_phases.md 191 | Launch boost 300 px/s for 0.4 s (`escort_boost_speed`, `escort_boost_seconds`) | Stats |
| assault_levels.md 316 | It is on the layout lint's `own_allowlist` | Implementation › Placement |
| open_space.md 277–279 | It is the last ambient draw; new patrols are appended after it (partly in the doc at 333) | Placement, linking |
| assault.md 287 | `TorpedoPool` size `ceil(max_time / (period × pool_period_factor)) + 1` = 4 at 0.45 | Ordnance page, or Implementation › Weapons |
| `energy_torpedo.tscn` | Every torpedo value (see the ordnance section); in no doc | Ordnance page |
| `torpedo_tube_mount.gd` 17–19 | The lock's `charge_seconds` follows the `telegraph` difficulty factor | Stats difficulty table |

**7. Truth check.** Everything checked matches.
- `dreadnought_config.tres`:
  - Parts: torpedo 200, missiles 220, broadsides 260, generator 160, core 900, engines 240.
  - Shield: 120, 3.0/4.0/6.0, pad 10.
  - Hull and death: `critical_core_ratio` 0.35, contact 25, score 1500, wreck 1.0, `capital_wreck` dreadnought,
    `emp_factor` 0.4, death 2.4 s with 10 blasts.
  - Caps 2/3; escort caps 6/4; broadside cooldown 3.2, ripple 0.25, turn cap 0.30.
  - The ram's 17 settings (2.0 / 8.0 / 2.0 / 0.5 / 8° / 6.5 / 1.2 / 0.4 / 0.3 / 560 / 300 / 2.0 / 35 / 150 / 50 / 16 / 2.0).
  - Movement: cruise 120, turn 0.35, loiter 700, close band 300, lose 1800 / 4 s, hunt leash 1400, return 90,
    perceive 1100, notice 0.8.
  - Jets, one-engine values, Assault values, wake 48/40/1.3, herd 900/20.
- `dreadnought_config.gd` DIFFICULTY_LEVERS/FLOORS/VALUES: with the difficulty.md factors they give exactly 244–249.
- `dreadnought.tscn`: part positions, hurtbox sizes, WakePoint, traverse 110/40, `pool_period_factor` 0.45, bays 0.8 / 0.6 /
  2, Mouth positions, `shove_speed` 260, mover values, `blast_spread_radius` 150.
- Mounts:
  - Heavy cannon: 220 / 2 / 0.35 / 0.7 / 900.
  - Missile fan: 5 rockets over 40°, 0.5 / 6.0 / 900, cone 8.
  - Torpedo tube: 1.0 / 7.0 / 1100, cone 10.
  - Torpedo 120 HP against Standard damage 50 = 3 shots.
- Chunks 2.5 / 1.0 / 40, speeds 60/90. Hub 4800 / 135 in `sector_hub.gd`:81–82.
- **New discrepancy candidate (1):** encounters.md 59–60 says the bosses have "no leash, no chase … the moment you pass the
  let-go range they go home". In the code (`dreadnought_brain.gd:767`) it waits `lose_seconds` (4 s) beyond `lose_radius`,
  and also returns when the hull is past its own `hunt_leash_radius` 1400. (Carrier and Fortress not checked.)
- Known rows: no `*RouteActions` class and no `spin_rate`.

**8. Special.** The torpedo facts (188, 201–212, 216–223, 239–242, 304, 400) are listed in the ordnance section below. The
boss-template gaps and the overlap with destructible_parts.md and boss_phases.md are under 2 and 3.

**9. Estimate.** About 300–340 lines (32–38 KB). Effort **L**. Risks:
- Keep the exact checklist heading.
- All 20 bare `test_*.gd` names exist today, and there are no `res://` paths.
- Two `### Parts` anchors.
- boss.md and enemy.md cite this doc as a "good example" while it does not yet follow them.

---

## space_fortress

`assault/scenes/enemies/space_fortress/ENEMY.md`. Boss template.

**1. Size and headings.** 362 lines, 43,558 chars. H1 l.1 "Space Fortress — the 360 degree boss you take apart sector by
sector". Before the first H2: Role/Fantasy (l.3–8), a plan block (l.10–12) and "Built so far / Not yet" (l.14–18). H2s:
- Stats l.22: hull, HP, contact, score, wreck, death, EMP, hazard profile and blast rules; 2 columns, no Setting.
- Parts (`Modules/*`, …) l.39: 9 parts (id, role, centre, hurtbox, HP, starts, sector), armour, sector shields.
- Phase ladder (`PhaseDriver`, …) l.68: 4-rung table and the `phase_snapshot()` keys.
- Difficulty (Phase 16 t8) l.91: per-level table, and why the raised caps do nothing.
- Batteries (t7) l.107: 5 mounts (rest, traverse, pools), attack gate, who may fire, critical, lights, EMP/death,
  persistent rockets.
- Geometry weapons (t16) l.142: spokes, ring pulse and core ring table; clocks, cue, spin, pool sizing, fairness, measured
  Assault density.
- Reinforcements (t8) l.189: bay table, Assault escort routes, caps, escort-fire row.
- Death l.219. EMP, homing, ward, tow l.227.
- Brain (`FortressBrain`) and movement (t6) l.233: facing rule, spins, Open Space zone and reposition, danger zones, Assault
  hold and bob, hazards, thrusters.
- Art l.265: sprite table and PixelLab provenance.
- Spawning l.284. Design checklist (IDEAS §43) l.289. Tests l.315. Files l.338. Level 1 placement l.353.

**2. Template: boss.** Where each part goes:

| Lines | Goes to |
|---|---|
| l.3–8 | the summary and Design › Behaviour |
| l.22–37 | Stats, with a Setting column. Rows 34–36 are rules: Design or system pages |
| l.39–66 | Design › Parts (prose) and Stats › Parts (Part \| Role \| Health \| Starts \| Setting). Centre, hurtbox and sector go to Implementation › Part nodes; the shield numbers to Stats |
| l.68–89 | Design › Phase ladder; `phase_snapshot()` (l.82–89) to Implementation › Phase driver |
| l.91–105 | Design › Difficulty (words) and a per-level Stats table |
| l.107–187 | Design › Behaviour and Telegraphs; the tuning to Stats; tick order and pool sizing to Implementation › Weapons; the density table (l.173–187) to Implementation › Tests |
| l.189–217 | Design › Escorts and Implementation › Reinforcement bays. The escort routes (l.202) go to Route actions; the fortress itself flies none |
| l.219–225 | Death |
| l.227–231 | Counterplay and Implementation |
| l.233–263 | Behaviour, Assault and Open Space, Brain and phases, Encounter use |
| l.284–287 | Spawning |
| l.315–336 | Tests |
| l.338–351 | Files |
| l.353–362 | Placement |

- **No home in the template:**
  - Art (l.265–282): Implementation › Scene or Files. The PixelLab provenance (l.280–282) is history.
  - Fairness rows (l.170–172): Tests.
- **Missing entirely:**
  - Status, Concepts and On this page.
  - Design › Telegraphs, Counterplay, and "Assault and Open Space".
  - Encounter use (hub draw, threat cost).
  - The `> **Undecided:**` line on the 240 s limit. It is only on boss_phases.md:88, waves_and_layouts.md:56 and
    discrepancies.md:55.

**3. Repeated shared rules.** The rule text goes; the fortress's own values stay.
- l.34–35 (the nearest open part pays): already on destructible_parts.md *What reaches a part* (57–60).
- l.36 HullCrusher, a placed structure stands: already on wrecks_and_cover.md 107–115.
- l.30, l.224 three wreck pieces: already on wrecks_and_cover.md 78–81.
- l.57–59 armoured hull, a locked part pings: already on health_and_armour.md 119 and destructible_parts.md 80.
- l.61–66 sector shields:
  - The rule is on destructible_parts.md *Shields on parts* (112); whether the sector-specific wording is all there was not
    checked.
  - The values 120 / 3.0 / 2.0 / 5.0 also stand on health_and_armour.md:216.
- l.70, l.80 ("≥ 2 aspects", "stepped while dying applies nothing"): already on boss_phases.md *The ladder* (28–48).
- l.74–77 triggers: already on boss_phases.md 55 and Stats 165–167. The consequences are element-specific; keep.
- l.91–105 Difficulty:
  - Cooldown factor: already on difficulty.md:121.
  - Herding: already on difficulty.md:66–67.
  - "Escorts stay Normal": already on difficulty.md:86–87.
  - The per-level table is element-specific: the second Stats table. The "caps do nothing" analysis goes to Known gaps or
    Implementation.
- Colours (battery yellow l.132, core yellow cue l.156, core orange l.77, generator cyan l.66, no hull light l.42–43):
  already on attack_warnings.md 36–44, 67. Keep only which part shows which cue.
- l.136–138, l.359 persistent rockets, the ENEMIES_CLEARED exception: already on waves_and_layouts.md 135–137.
- l.189–217 bays: the fortress's values are already duplicated on boss_phases.md Stats 179–190 (hangar 3/12 s, Assault 2/14
  s, surge 4, defenders 2, caps 6/4, doors 0.8/1.0/2.0). **Decide which table owns them.**
- l.219–225 death: already on boss_phases.md *When a boss dies* (128–137) and Stats 225.
- l.227–231 EMP share: already on jamming_and_emp.md 101, 182. "Never repaired": already on health_and_armour.md 97.
- l.245–253 hub idle and leash: the numbers are already on enemy_behaviour.md:129 (1400 / 2600 / 0.8) and encounters.md:183
  (4200, −45°). Keep its own values in Stats.
- l.33, l.258–261 hazard avoidance: the rule is already on hazards.md; the element's numbers stay.
- l.202 escorts flying bay routes with their brains suspended: **missing on enemy_routes.md** (l.23 says only that bosses
  run their own logic). Element-specific (only `space_fortress.tscn` authors `RouteLaunchPath`); keep it.
- l.145 (it spares the owner set): projectiles.md not checked.

**4. History to remove.**
- No line labelled "Build state", but l.14–18 "Built so far / Not yet" is a 5-line build-state block. "Spokes and ring are
  code-drawn" is already in Known gaps.
- Plans pointers: l.10–12, 3 lines naming 5 `docs/plans/` paths. No epics-done.
- Headings: l.91, 107, 142, 189, 233. l.39 and l.68 carry code names. Keep l.289 exactly.
- Prose:
  - l.3–4: Phase 11, "replaced level 1's legacy space station (retired … t11)", t13.
  - l.34–36: Phase 19, t17, t12.
  - l.65 "the Ph5 rule"; l.70 IDEAS §25; l.72 "built so far (t5, t6)"; l.79, 86–89 (t6/t7/t8/t16); l.99 Phase 20 t11.
  - l.121 §26; l.132 Phase 20 t4; l.137 Ph10; l.153 §25; l.154 "kept per IDEAS §39"; l.156; l.173 §2.7.6.
  - l.184–187 ("planned upper bound", "station's legacy rate"); l.191 §2.2; l.202 Phase 15 t18; l.205 §26.
  - l.236, 243 (t7/t16); l.249, 258 (Phase 19); l.267 t9; l.282 "Phase 10 route (DECISIONS, Phase 11 t9)".
  - l.313 "Phase 17's scope"; l.324; l.326 "plan §2.7.7", "plan §2.5.7"; l.332 "retired station's tests … migrated here in
    t11 (plan §2.11)".

**5. Inbound links.**
- One anchored link: `docs/game/systems/destructible_parts.md:150` → `#parts-modules-enemymodules-modularhull-beside-them`.
  **Will break**: `### Parts` twice gives `#parts`/`#parts-1`.
- plans/epics-done: 0 anchored.
- 16 unanchored links elsewhere, unaffected.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| encounters.md:183 and the `.tres` | `threat_cost` 30 | Stats |
| boss_phases.md:189 | Launch boost 300 px/s for 0.4 s (`escort_boost_speed`, `escort_boost_seconds`) | Stats (escorts) |
| boss_phases.md:88, waves_and_layouts.md:56, discrepancies.md:55 | The 240 s limit is undecided (a rule of the fight or a safety net); l.357 gives only the number | A `> **Undecided:**` line in Design |
| assault_levels.md:283, 316 | Lint L8: SpaceFortress is on `cleared_own_allowlist`/`own_allowlist` | Implementation › Spawning |
| `fortress_spoke_beam.tscn` | `blocked_by_cover = true` (the spokes stop at cover); l.126 covers only the battery's `line_clear` | Stats/Design |
| encounters.md:99 | "A big fight keeps the hub quiet" | Link it from Encounter use |

Two related places need no move: global.md:419 (`RadialAttackPattern` ignores rotation) stays there, and enemy-roster.md
408–419 only repeats the doc (its heading carries "Phase 11 boss").

**7. Truth check.**
- `space_fortress_config.tres`:
  - Parts: battery 260, hangar 300, shield node 360, core 1500, `max_health` 1500.
  - Sector shields: 120, 3.0/2.0/5.0, pad 8.
  - Ladder and death: `shields_exposed_battery_losses` 2, `critical_core_ratio` 0.4, death 2.4 s / 10 blasts,
    `emp_factor` 0.4.
  - Turning and spin: turn 0.22, Assault 0.3, `beam_spin_rate` 0.5, `critical_spin_rate` 0.6, `idle_spin_rate` 0.08.
  - Zone 600 × 0.6 = 360.
  - Escorts and core ring: escort caps 6/4, surge 4, `core_ring_*` 2.0/12/10/210/60/0.24, cue 0.5.
  - Difficulty: `danger_side_bonus` [0, 250, 350, 450] and `critical_ring_period` floor 3.2. All match.
- `space_fortress.tscn`:
  - Part centres; hurtbox radii 176/22/26/44.
  - Batteries: rests 45/135/225/315/0, traverse 100 (sweep 140), `pool_period_factor` 0.6.
  - Bays: hangar 3/12/2, doors 0.8/2.0, Assault 2/14; defenders 2, door 1.0; route speed 220.
  - Body: `shove_speed` 260; thrusters at r 184, 67.5°.
- Weapon scenes:
  - Spoke beam: 1.2 / 2.5 / 0.15 / 900 / 14 / 0.55 / width 4.
  - Pulse ring: 640 / 300 / 24 / 2 × 50° / 30°/s / 14 / 1.0.
  - `enemy_bullet.tscn`: 18 s / 2400.
  - Mount ranges: 400 / 420 / 760 / 900. Sweep telegraph 0.9.
- Code and layout: `fortress_brain.gd` `STATION_KEEP` 250, `THRUSTER_IDLE_ALPHA` 0.35, `FACE_REACH` 10000.
  `level_1_layout.tscn` `enemies_cleared_timeout` 240.
- Not checked: hub "draw 21", the 360 × 357 drawn size, a well's drag of 13 px/s, layer/mask 0, the density figures, the
  22 PNG count.
- **Known row `spin_rate`: still present at l.170** (`spin_rate × (176 + 250)`). l.162 and l.243 correctly say
  `beam_spin_rate`. No `*RouteActions` class is named.
- **New discrepancy candidate (1):** l.27 says the hull HP is "`core_health` 1500 (root `Health`)". In the code the root
  Health is the ShipConfig field `max_health` = 1500, which the config comment says "mirrors `core_health`". The Stats
  Setting must name `max_health`.

**8. Boss-template gaps.**
- Parts: the table exists but needs the Part | Role | Health | Starts | Setting columns, plus prose on what destroying each
  part gives: lane quiet, sector bared, drones stop, death. The armour and locked-part paragraphs duplicate
  destructible_parts.md.
- Phase ladder: a table with no player-facing prose. The triggers duplicate boss_phases.md Stats 165–167.
- Escorts: no Design prose. The values are duplicated on boss_phases.md Stats 179–190.
- Death: code-only (l.221–225). Write the player view: blast chain, spin, tint, escorts scuttled, three hull pieces as
  cover.
- Placement: "Level 1 placement" (l.353–362), plus the hub anchor at l.4 and l.245, plus the L8 allowlist.
- Reinforcement bays: take l.191–193 and l.204. The trap at l.209–215 goes with Tests.

**9. Estimate.** About 280–310 lines (33–37 KB). Effort **L**. Risks:
- About 20 `test_*.gd` names appear, all existing.
- The heading and the verb "Which sector do you open?" must stay byte-identical: the roster glance row is checked.
- The destructible_parts.md:150 anchor.
- boss_phases.md, health_and_armour.md, encounters.md and enemy_behaviour.md already carry fortress numbers, so each needs
  one home to avoid three copies.

---

## heavy_gunship

`assault/scenes/enemies/heavy_gunship/ENEMY.md`. Boss template; see 2 for why.

**1. Size and headings.** 326 lines, 35,080 chars (`wc`), 15 H2s. No Status and no summary. Lines 3–7 are `**Role:**`/`**Fantasy /
threat:**`; lines 9–11 a `Plan:` block. H2s:
- Stats (15): no Setting column; mixes hull, body shape, hull reach, crushing, speed and scene file.
- Parts (…) (30): parts table (HP, rect, edge, mount), the flush-edge rule, vents, the cannon shield.
- Behaviour (…) (61): state diagram, the hull-phase ladder table, one bullet per phase (APPROACH … EMERGENCY), cover boost,
  weapons, Assault life, EMP and tow. Two `**Difficulty**` paragraphs (145–157).
- The broadside wall (Phase 18 t13) (159): burst vs wall table and the fairness maths.
- Art (t9, §2.10) (185): texture table. Lights (204): light table.
- On an Assault route (216): route action table and rules. Spawn notes (245): builder, level 1, body mask.
- Design checklist (IDEAS §43) (258). Tests (284): rules for new tests. Files (298): tree, hub placement (309–310), gate
  list (312).
- Encounter lifecycle (Phase 13) (314). Idle profile (Phase 14 t12, plan …) (318). Assault: route actions (322), a short
  duplicate of 216.

**2. Template: boss.** boss.md covers "a large ship with destructible parts and a phase ladder". The gunship has 6
`EnemyModule` parts and a `BossPhaseDriver` (tscn 89–104), and boss_phases.md:24 says it "is not a boss but uses the same
ladder".

| Template section | Comes from |
|---|---|
| Design/Parts | 30–57, in words |
| Design/Phase ladder | 73–86, 95–112 |
| Design/Behaviour | 88–94, 113–122 |
| Design/Telegraphs | Lights 204–214, the wall warning at 178 |
| Design/Counterplay | 3–7, 101–105 (fly round the covered vent), the wall's "go round it" (163) |
| Design/Assault and Open Space | 88–89, 128–136 |
| Design/Difficulty | 145–157, without numbers |
| Design/Death | 22 (wreck piece only; no death sequence, boss_phases.md:238 "ladder only") |
| Stats + Stats/Parts | 15–28, 34–40, 165–171, config fields |
| Implementation/Part nodes | 44–57 |
| Implementation/Phase driver | 73–86 |
| Implementation/Weapons | 124–127, 173–183 |
| Implementation/Route actions | 216–243 and 322–326, merged |
| Implementation/Encounter use | 309–310, 314–320 |
| Implementation/Spawning + Placement | 245–256 |
| Implementation/Tests | 284–296, 312 |
| Implementation/Files | 298–307 |

- No Escorts and no Reinforcement bays: leave both out.
- No home in the template: the Art texture table (185–202) goes under Scene or Files. The "Why 160°" (182) and "Why the
  body mask is 0" (255–256) explanations are reasons: keep them short in Implementation. The rules for new tests (288–296)
  go under Tests; whether they belong in tests/README.md was not checked.

**3. Repeated shared rules.**
- 26 hull reach, a blast paid by the hull bar: already on hazards.md *Big ships* (80–86).
- 27 HullCrusher, crushes placed structures while boosting: already on wrecks_and_cover.md 105–116. Keep "not on a route"
  and the explosive-wreck cost as one line with a link.
- 44–48 flush-edge rule, a part hit is also a hull hit: already on destructible_parts.md 70–72. Keep the HomingPoint and
  `homing_point(from)` details in Implementation.
- 50–51 vents (closed hurts once, open twice): already on destructible_parts.md 106–110.
- 53–57 cannon shield:
  - "Protects only the cannon": already on destructible_parts.md 118.
  - Arc, capacity and timings: also in the health_and_armour.md comparison table (213); the values stay in this Stats.
  - The corner slip and the Sniper Shot: element-specific.
- 73–74 the ladder never steps back: already on boss_phases.md 30–32.
- 76–80 the ladder's triggers: already on boss_phases.md 53 and Stats 160–161. The per-phase detail is element-specific.
- 107–109 dumb rockets in a lit jammer: already on jamming_and_emp.md 73. CoverDetour, and Easy staying Dumb: already on
  difficulty.md 70.
- 113–122 boost behind a wreck: the rule is already on wrecks_and_cover.md 122 and difficulty.md 68; the numbers stay.
- 125–126 guns hold fire when a wreck is in the line: already on wrecks_and_cover.md *Guns that hold fire*.
- 137–139 EMP: the general rule is already on jamming_and_emp.md 85–103. "A vent in progress stays open through the EMP"
  is element-specific.
- 140–143 own rockets pass through it: already on projectiles.md 59 and ROCKETS.md:33.
- 145–157 Difficulty:
  - "Takes cover from Normal; vent cover on Very Hard": already on difficulty.md:68.
  - The per-level values (`emergency_period`, `break_rearm`, `vent_seconds`, `heat_limit`, `boost_takes_cover`,
    `vent_takes_cover`, rocket turn and lead, wall warning 0.78/0.6/0.51/0.5) go in a second Stats table.
  - The shared factor table stays on difficulty.md.
- 208–212 light colours: already on attack_warnings.md 40, 42. Keep only which light sits where.
- 218–221, 229–242 route rules (fires only in view, a refused cue is never retried, only the named gun fires): already on
  enemy_routes.md 44–60. The action table and the pod rear-arc rule are element-specific.
- 314 Encounter lifecycle: already on encounters.md 36–55 and 249–287. Delete it; keep one line in Encounter use.
- 318–320 Idle profile: the generic mechanics are on global_enemy_ai.md:252. Keep one line (LOOP, `idle_speed` 0.4).
- 322–326 duplicates 216–243: merge.
- Not in this file: the RETREAT squad post. The rule is already on squads.md:148.

**4. History to remove.**
- No Build state block.
- **Plans pointers: 6**, on lines 9 (2), 10 (2), 11 and 318 (in a heading). No epics-done.
- Headings: 159, 185, 314, 318. Headings 30 and 61 carry code names. Heading 258 "IDEAS §43" stays.
- Prose:
  - Phase and task keys on 11, 23, 26, 27, 48, 53 ("Phase 5"), 73, 99, 108, 113, 140, 145, 147, 152, 155, 198, 251,
    282 ("Phase 17's scope"), 309, 312.
  - Old-behaviour wording: 122 "exactly the old one"; 148–150 "Phase 16 had held them at Normal's … since Phase 18 … a
    one-off Phase 20 run of 24 seeds"; 202 "The pre-Phase-10 `heave_gunship.png` … are deleted".
  - 85 "IDEAS §25".
  - `ph10_exit_keys.gd` (136, 288) is a real file name; keep it.

**5. Inbound links.**
- `docs/game/systems/destructible_parts.md:148` → `#parts-modules-enemymodules-modularhull-beside-them`. **Will break.**
- The internal link at 286 `[Files](#files)` is stable if `### Files` stays unique.
- Unanchored links are safe: game-reference.md:37, PROJECT.md:97, enemy-roster.md:335 and 730, difficulty.md:69,
  boss_phases.md:13, destructible_parts.md:11.
- plans/epics-done: 15 files mention it, 0 anchored.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| squads.md:148, global_enemy_ai.md:222, brain:289 | It posts RETREAT on entering EMERGENCY; the Support Ship answers | Design/Behaviour (one line + link); Implementation/Brain |
| encounters.md:181, 227 | Hub leash 2300; `threat_cost` 10 (`.tres`) | A Stats row for the threat cost; the leash stays on encounters.md |
| encounters.md:258 | At most one live Heavy Gunship in random groups (`TYPE_CAPS`) | Stays there; link it |
| open_space.md:335, 363 | HeavyGround: well at (−2900, 395), 780 px from the anchor; derelict r 45 at (−2130, 690); the clearance exception | Stays there; link it from Placement |
| open_space.md:277 | rng draws 18–22, the gunship's is 19 (partly at 309) | Placement |
| enemy-roster.md:355 | Lint L8 `clears_in_time` checks it in an `ENEMIES_CLEARED` section | Implementation/Spawning |
| enemy-roster.md:807 | Spawn it at design-unit y −400…−600 so it enters from above | Implementation/Spawning |
| assault.md:458–462 | The root re-applies `collision_damage` to `contact_hit_box` in `_ready()` (gunship.gd:202–203) | Implementation/Scene |
| assault_levels.md:455–487 | Level 1 placements and difficulty-masked cues (duplicated at 248–254) | Keep one line, link assault_levels |
| enemy-roster.md:332–363 | Repeats Behaviour, Phases and Difficulty, with "(Phase 15 t15)" and "(Phase 19)" in it | Roster cleanup, outside this file |

**7. Truth check.** Every value checked matches.
- `heavy_gunship_config.tres`:
  - Hull: 700 HP, contact 30, score 300, wreck 0.5.
  - Movement: speed 140, acceleration 120, turn 0.9.
  - Ranges: 560 / Assault 420 / min 260; orbit 0.16 (0.26 in Assault).
  - Break: 360 / 0.7 / 3.0.
  - Overheat 0.6, emergency 0.3, heat limit 4, vent 2.2 s, vent speed factor 0.6.
  - Emergency: period 5.0, boost 420 for 0.9 s, missile window 2.0, rear arc 200, range 800. The Assault hold is
    420 + 120 = 540.
  - Cover: 650 / 36 / 160 / 450 / 1.0.
  - Shield: 120° / 60 / 2 / 4 / 5.
  - Engage 9, exit 300/240, lose 1500, `idle_profile` LOOP, idle speed 0.4.
- `heavy_gunship.tscn`:
  - Parts: batteries 160 ×2 at (±40, 10), cannon 200, missiles 140, vents 0 HP locked with `hull_share` 1.0.
  - Slot variants and traverses as documented; root `collision_mask` 0; `ContactHitBox` damage 30.
  - Phase resources 0.6/34 and 0.3/35.
- Mounts: broadside wall 5 / 28 / 0.6 / 2 / 0.35 / 300 / 700 / 2.6; burst 0.4 / 4 / 0.12 / 2.2; heavy cannon 220 / 3.2;
  rocket battery 0.5 / 2 / 0.35 / 900 / 5.5; pursuit rocket 1.6 / 0.8 / 6.0.
- Difficulty (`DIFFICULTY_VALUES`): `heat_limit` [3,4,4,4], `boost_takes_cover` [F,T,T,T], `vent_takes_cover`
  [F,F,F,T]. The levers give exactly 6.5/5/4/3.75, 3.9/3/2.4/2.25 and 2.86/2.2/1.87/1.76.
- Layout W19_62_0s: speed 140, hold 8.6, speed after 200, cannon cue at 2.6 with mask 8, port cue mask 14, delay 0.8.
- Every named `test_*.gd` exists. No `res://`.
- **Mismatches in this file: none.**
- **New discrepancy candidates in other files (2):**
  1. `assault_levels.md:457` says "`cannon` and `rear_missiles` exist but no Level 1 gunship uses them". The same page's
     table (487) and the layout's `CueVeryHard` give a Very Hard `cannon` cue at 2.6 s.
  2. `assault.md:459` says every ramming subclass's `.tscn` authors `ContactHitBox` `damage = 20`; `heavy_gunship.tscn`
     authors 30.
- Known rows: the doc names the file `heavy_gunship_route_actions.gd`, not a class. No `spin_rate`.
- Not checked: "≈ 770 px broadside reach" (128), the measured vent exposure of 0.3–0.6 s (104).

**8. Special.**
- Escorts: none; leave the section out.
- Death: write it from 22, 112 and wrecks_and_cover.md.
- Stats/Parts: add the Starts column (weapon parts open, vents locked) and the Setting column (`max_health` on each
  `EnemyModule`).
- Placement: merge 245–256 and 309–310.
- Cut the shared rules: flush edge, vents, shield-on-part, "never steps back".

**9. Estimate.** About 230–260 lines (24–27 KB). Effort **L**: dense prose must split three ways, and the two route and two
difficulty passages must be merged. Risks:
- The destructible_parts.md:148 anchor.
- Keep only existing test names.
- Keep the heading and the verb "Which side do you strip first?".
- Do not lose the test-writing traps (288–296). They are the only home of the `_fresh_idle_delta` rule.

---

## bomber

`assault/scenes/enemies/bomber/ENEMY.md`. Enemy template.

**1. Size and headings.** 168 lines, 18,782 chars. H1 "Bomber — area-denial bomb-dropper"; Role/Fantasy at 3–4; a Build
state block at 6–9. H2s:
- Stats (13): no Setting column.
- Behaviour (27): brain, prediction maths, choice, bombing line, APPROACH, bay warning, RUN/ESCAPE/REPOSITION, mover,
  jammer, ordnance, what a bomb is, route, death.
- Difficulty (Phase 16 t5) (72): per-level table, pool growth.
- Hub idle (t19) (89). Spawn notes (100). Tests (104). Files (110). Design checklist (IDEAS §43) (122).
- Encounter lifecycle (Phase 13) (148). Squad reactions (Phase 14 t6, plan …) (152). Idle profile (Phase 14 t12, plan …)
  (160). Assault: route actions (164).

**2. Template: enemy.**
- Summary ← 3–4.
- Design:
  - Behaviour ← 27–62 in words (choice, line, run, escape).
  - Telegraphs ← 47–55 (bay doors, light).
  - Counterplay: none written today; it is implied by the verb and rows 5 and 9.
  - Assault and Open Space ← 61–62, 89–98.
  - Difficulty ← 74, 83–85, without numbers.
- Stats ← 13–23 plus the config fields scattered in prose. The second table ← 76–81.
- Implementation:
  - Scene ← 20–23. Brain and phases ← 29–46, 92–98, 154–157.
  - Weapons ← 65 (link to the ordnance page). Route actions ← 67, 164–168.
  - Encounter use ← 148–162, condensed. Spawning ← 100–102. Tests ← 104–106. Files ← 110–120.
- No home: 66 ("What a bomb is") belongs on the new family page. The prediction formulas (30–34) are Implementation detail.

**3. Repeated shared rules.**
- 66 (one shot defuses, a pop with no blast): already on projectiles.md 72.
- 65 (`persist_after_owner_death`, outlives the bomber): already on projectiles.md 122.
- 64 (a pursuit bomb flies straight in a lit jammer): already on jamming_and_emp.md 69.
- 67, 74 (route ships act only on cues and play as Normal): already on enemy_routes.md 86 and difficulty.md "Where the level
  takes effect".
- 78–85 factors: already on difficulty.md Stats 119, 123. The per-level table (76–81) stays as the second Stats table. Pool
  growth and "ordnance timings do not scale" are element-specific.
- 89–98 idle, notice, lose, "finish the run before returning": already on enemy_behaviour.md 22–35. The radii and the
  inequality are element-specific.
- 148–150 (track grace 2 s, search 5 s, ×0.5 notice, 0.75 re-engage): already on encounters.md 36–56, 270–274. Delete; one
  line under Encounter use.
- 152–158 (a boost makes it lay mines; 3.0 s per reaction): already on squads.md 76–77, 133, 146. The capture-stretch details
  go to Implementation.
- 160–162 LOOP idle: already on enemy_behaviour.md 22 and global_enemy_ai.md 252. Keep `idle_profile` LOOP as a Stats row.
- 49, 54, 56, 136 (yellow CHARGING, red ARMED): already on attack_warnings.md 39–40, 81. Remove the colour words.
- 140 (smoke from 35 %): already on health_and_armour.md Stats 203.
- 146 (bombs pass through wrecks): already on wrecks_and_cover.md 62.
- 68 (score 80): already on scoring.md 255. Remove it here; points live only there.

**4. History to remove.**
- Build state block 6–9: 1 "Build state" line, 4 lines in all, with 2 `docs/plans/` paths (line 8) and 1
  `docs/epics-done/` path (line 9).
- Headings: 72, 89, 148, 152 and 160 (two of these carry plans paths). Heading 122 stays.
- Prose: 47 (Phase 17 t5); 64 (Phase 19); 96 ("The §2.10 inequality"); 106 (t9, t10, Phase 17 t5, Phase 20 t6); 146
  ("Phase 19, recorded there", "declined in Phase 20", "phase 17's scope").
- Pointers: 5 in all (lines 8 ×2, 9, 152, 160).

**5. Inbound anchored links.** None (0); plans/epics-done 0. Unanchored links from assault.md 222 and enemy-roster.md 792
should point to the family page once it exists.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| enemy-roster.md 711 | `hazard_avoidance` 0.6, `hazard_margin` 70, `hazard_resistance` 0.4, `wreck_chance` 0.6, `wreck_size` 2, `explosive_wreck_chance` 0.5 (match `bomber_config.tres`) | Stats |
| encounters.md 174, 223 | `threat_cost` 4 | Stats |
| enemy_behaviour.md 118 | Time limit 8.0, exit speed 260 (`exit_speed`, a config default) | Stats |
| assault_levels.md 132, waves_and_layouts.md 136 (lint L8) | Never in an `ENEMIES_CLEARED` section | Spawning |
| open_space.md 273, 291; encounters.md 174 | Hub draw 11, `specialist_ring_radius` 1700, `bomber_anchor_bearing_deg` 45 | Spawning, linking |
| gravity_field/HAZARD.md 1–31, hazards.md 31 | A gravity bomb leaves a slowing field where it bursts | Ordnance page |
| hazards.md 61, global_hazards.md 128 | Gravity and pursuit bombs bend in a pull | Ordnance page |
| `enemy_ordnance.gd` 154 (code only) | A gravity bomb blasts by itself at the aim distance + `max_travel_margin` 120 | Ordnance page |
| global_hazards.md 54 | "A 0.6 Bomber crosses a weight-0.5 [laser] wall head-on" | Known gaps |

**7. Truth check.** Matches:
- `bomber_config.tres`: HP 150, contact 35, score 80, perceive/lose 650/1700.
- `bomber_config.gd` defaults: speed 240, acceleration 260, turn 1.6, run 170, escape 1.6, approach angle 35, gravity lead
  120, pursuit range 300, bay 0.5, replan 0.25, approach cap 6, gravity range 420, drop margin 64, engage 8, mine speed
  150/440, notice 0.35, idle radius 150.
- `bomber.tscn`: body 96 × 44, contact 35, pools 4/10/4. Sprites 104 × 56, rotation π.
- Difficulty and pool arithmetic: all match the factors. Mines 5 × ceil(8/3.2) = 15; gravity 5/6; pursuit 4.
- `lose_radius` inequality: max(520 + 220 × 1.6, 3 × 440 + 180) + 100 = 1600.
- Route defaults: bay 0.5, mines 4 / 0.25, drop hold 0.4, `min_gravity_bomb_speed` 1800/16 = 112.5.
- Not checked: the "chain delay 0.2" inside `ordnance_tail` 8.45.

**New discrepancy candidates (3):**
- (a) hazards.md 61 says "guided rockets of both sides and gravity bombs bend in a pull". The code also bends pursuit bombs
  and the energy torpedo: `EnemyOrdnance.hazard_pull_scale()` is 1.0 for every non-mine kind, and `_move()` calls `_bend()`
  in the PURSUIT_BOMB branch.
- (b) bomber line 66 says the gravity bomb "flies straight at its launch speed and ends at 16 s / 1800 px". The code bends
  it in pulls, blasts it at the aim distance + 120 px, and leaves a gravity field.
- (c) bomber line 65 says the pool sizes "follow `EnemyOrdnanceScenes.pool_size_for()`". That returns a flat 4 for bombs;
  the bomb pools are sized by `Bomber._bomb_pool_size()` = max(4, ceil(max_time / `min_run_period`)). Minor.

Known rows: the doc names the file `bomber_route_actions.gd`, which has no class_name; no `*RouteActions` class.

**8. Special.** The ordnance facts are at 3, 18, 56–59 (the run's drops are element behaviour: keep), 64, 65, 66 (move
whole), 67 (the `min_gravity_bomb_speed` and `ordnance_tail` part), 83–85, 131, 137, 146. Details in the next section.

**9. Estimate.** About 150–175 lines (14–17 KB) once 66 moves out and 148–162 shrink. Effort **M**. Risks:
- 14 bare test names, all existing.
- Row 11 cites a test function, `test_open_space_cold_start_…`, which the gate does not check.
- Keep the checklist heading.

---

## Ordnance family page (bombs, gravity bombs, torpedo)

**The folder `assault/scenes/projectiles/enemy_ordnance/`.**
- `enemy_ordnance.gd`: `EnemyOrdnance` (Area2D), `signal expired`, `enum Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`.
  - Exports: `arm_delay`, `trigger_radius`, `warning_time`, `blast_radius`, `blast_damage`, `blast_frames` 3,
    `max_travel_margin` 120, `eject_time` 0.3, `mine_life` 8, `fizzle_time` 0.3, `steer_window` 1.5, `turn_rate` 1.2,
    `steer_lead` 0.6, `final_speed` 380, `accel` 600, `body_radius`, `body_color`.
  - Constant `GRAVITY_FIELD_SCENE`.
- `enemy_ordnance_scenes.gd`: `EnemyOrdnanceScenes` with `GRAVITY_BOMB`, `MINE`, `PURSUIT_BOMB` and `ENERGY_TORPEDO` (not in
  `scene_for()`), plus `export_of()` and `pool_size_for()`.
- Every scene has a HurtBox on layer 512 / mask 96, a ProximityArea with mask 128, and a `Pop` ExplosionEffect.

| Scene | Health | Hurt r | Arm | Trigger r | Warning | Blast r/dmg | Lifetime (time / distance) | Extra |
|---|---|---|---|---|---|---|---|---|
| `gravity_bomb.tscn` | 1 | 11 | 0.3 | 80 | 1.0 | 48 / 40 | 16 / 1800 | |
| `pursuit_bomb.tscn` | 1 | 11 | 0.0 | 48 | 0.0 | 40 / 30 | 10 / 2400 | steer 1.5, turn 1.2, final 380 |
| `energy_torpedo.tscn` | 120 | 16 | 0.6 | 70 | 0.5 | 72 / 25 | 10 / 2400 | steer 3.0, turn 0.6, lead 1.0, final 320, accel 200; sprite `projectiles/energy_torpedo.png` |
| `mine.tscn` | — | — | — | — | — | — | 10 / 0 | the PROXIMITY mine, script `mines/enemy_mine.gd`; stays on MINES.md |

`mines/` is the mine family, already documented in MINES.md. It is out of scope except as a link.

**Who uses them.**
- Bomber: all three bomb pools (`bomber.tscn` 123–138) and `bomber_route_actions.gd`.
- Dreadnought: through `TorpedoTubeMount` (`defense_turret/mounts/torpedo_tube_mount.gd/.tscn`, variant 10). Only
  `dreadnought.tscn` authors `variant = 10`.
- Mine Layer: only `mine.tscn` (`mine_layer.tscn`:14).
- No other enemy uses the gravity bomb, the pursuit bomb or the torpedo. `EnemyRocket` and `EnemyMine` only reference the
  base class (`EnemyMine extends EnemyOrdnance`).

**Facts to move, and their sources.**

| Source | Facts |
|---|---|
| bomber/ENEMY.md | 64 (jammer), 65 (`drop()`, pools, persist), 66 (the whole "What a bomb is" paragraph), 67 (`min_gravity_bomb_speed` 112.5, `ordnance_tail` 16 / 10 s), 85 (ordnance not scaled by difficulty), 146 (passes through wrecks; no difficulty of its own) |
| `bomber_config.gd` 105–141 | The dropper's overrides, written at `drop()` (values equal the scene's). Gravity: `gravity_bomb_speed` 120, arm 0.3, fuse 1.0, blast 48/40. Pursuit: `pursuit_launch_speed` 90, steer 1.5, turn 1.2, final 380, lead 0.6, trigger 48, blast 40/30. Mine: `mine_eject_speed` 160 |
| dreadnought/ENEMY.md | 188, 201–212 (the torpedo: steers 3 s, straight in a lit jammer, second PURSUIT_BOMB scene, 120 HP, three Standard shots, ≤ 10 s); 216–223 (a fan rocket detonates on its own torpedo; turn-taking); 239–242 (masks: proximity 128, HurtBox 96, ContactBlast 256); 304 (the charge overtakes its own torpedo); 400 (passes through wrecks and asteroids); 430–431 (test rows) |
| `torpedo_tube_mount.gd/.tscn` | `launch_speed` 160, `charge_seconds` 1.0 (a `telegraph` lever), pool `ceil(max_time / (period × pool_period_factor)) + 1`, `torpedoes_refused`, `fires_past_cover()` true |
| assault.md | 214–223 (code description: leave one line and a link) and 287–288 (torpedo pool) |
| Shared pages: keep, add a link | global_combat.md 233 (TORPEDO_TUBE variant); global_hazards.md 128 (bend opt-in) |
| System pages | hazards.md 31, 61 (gravity field; bending, see candidate (a)); projectiles.md 72–74 (shoot-down), 122–123 (outlives owner; the gravity field stays), 155 (lifetimes link only to ROUNDS/ROCKETS: add the new page) |
| Other pages | jamming_and_emp.md 69, wrecks_and_cover.md 62 and 135, gravity_field/HAZARD.md 1–31, BULLET_POOL.md 80–112, enemy-roster.md 441–443 and 792, MINES.md 19 and 60 |

**Draft outline.** The page is `assault/scenes/projectiles/enemy_ordnance/BOMBS.md`. Add it to documentation.md §2, in the
"Enemy weapon family" row.
- H1 `# Bombs — gravity bomb, pursuit bomb and energy torpedo`. Status `Implemented`. Two sentences. Concepts: projectiles,
  hazards, jamming_and_emp, wrecks_and_cover; links to MINES.md, Bomber, Dreadnought.
- `## Design`:
  - What all three share: they can be shot down, are set off by proximity, blink a warning, blast, outlive the dropper, are
    never scored and pass through cover.
  - Gravity bomb: flies straight, blasts by itself past its aim and leaves a gravity field.
  - Pursuit bomb: steers, then accelerates straight; it gives no warning.
  - Energy torpedo: slow, with a long steer; takes three Standard shots and has a long lock.
  - Hazards and jammers: they bend in pulls and fly straight in a lit jammer.
  - Who drops them: a Bomber / Dreadnought table with links.
- `## Stats`:
  - One table per kind, Property | Value | Setting, from the scene exports.
  - The Bomber's override fields as "set by the Bomber at the drop".
  - The torpedo's launch speed and lock are the mount's settings.
- `## Implementation`:
  - The scene and its layers.
  - The `EnemyOrdnance` contract: `expired`, `reset()`, `launch()`, one clock, the proximity poll, `ContactBlast.spawn`,
    `_leave_gravity_field`.
  - `EnemyOrdnanceScenes`.
  - Pools: the Bomber's three, `difficulty_pool_sizes()`, the Dreadnought's `TorpedoPool`.
  - Route actions: `ordnance_tail`, `min_gravity_bomb_speed`.
  - Tests: `test_enemy_ordnance.gd`, `test_enemy_bullet_lifetime.gd`, `test_enemy_projectile_lifetime_sweep.gd`,
    `test_hazard_projectiles.gd`, `test_route_actions_ordnance.gd`, `test_turret_mount_variants.gd`,
    `test_difficulty_weapons.gd`, `test_seeking_ordnance.gd`. These were not opened.
  - Files.

---

## jamming_structure

`assault/scenes/enemies/jamming_structure/ENEMY.md`. Enemy template; it also covers `sector_jammer` and `pulsed_jammer`.

**1. Size and headings.** 167 lines, 14,298 chars. H1 "Jamming Structure — the tower that switches the player's
abilities off". L3 is already a concepts sentence linking jamming_and_emp.md, but not in `**Concepts:**` form.
Role/Fantasy/Counterplay at L5–11, a Build state block at L13–16. H2s:
- Turret link (Phase 20 t2) L20: the link API, faster cooldown, line look, kill stun; "Linked" placements L33–35.
- Variants L37: a table (scene, HP, radius, cycle, stabilisation, score, body r, modes) plus one sentence (L45–46) and the
  shared values (L48).
- Stats L52: damage, speed, body, field node, scene/config; no Setting column.
- Behaviour L64: the field as a hazard, the pulsed cycle, enemies ignoring it, seekers flying straight, EMP, Assault drift.
- Visuals L90: the code-drawn ring, the StateLight.
- Config exports L99: a table with meanings, and the difficulty sentence L111.
- Spawn notes L115. Files L126, with the tests in prose at L138. Design checklist (IDEAS §43) L143.

**2. Template: enemy.**
- Status and the two sentences ← L5–11.
- Design:
  - Behaviour ← L64–70, 85–88 (words).
  - Telegraphs ← L69, 92–95 (ring flicker, light).
  - Counterplay ← L9–11.
  - Assault and Open Space ← L42 (sector is Open Space only), L85–86.
  - Difficulty ← L108, 111 (words).
- Variants ← L37–48, rewritten as two paragraphs.
- Stats ← L39–43 (per-variant values as one comparison table with a Setting column: `max_health`, `field_radius`,
  `stabilise_seconds`, `cycle_*`, body radius) + L48 + L101–109. Second table: `link_cooldown_factor` per level.
- Implementation:
  - Scene ← L56–60, 90–95 and L14 (art).
  - Weapons: none.
  - The link API ← L20–31.
  - Encounter use ← L15, 33–35.
  - Spawning ← L115–122.
  - Tests ← L138–139.
  - Files ← L126–136.
- Nothing lacks a home. "Turret link" is Design (in words) plus Implementation (the API).

**3. Repeated shared rules.** jamming_and_emp.md was opened.
- L5–6 (what the lock refuses and never touches): already on jamming_and_emp.md L31–37.
- L9 (the lock lifts 0.75 s after leaving), L66–68 (stabilise; the largest wins on overlap): already on jamming_and_emp.md
  L54–55. The value stays in Stats.
- L69–70 (the pulsed cycle; warning and quiet count as outside): already on jamming_and_emp.md L58 and hazards.md L127.
- L71–74 (enemies fly through): already on jamming_and_emp.md L60 and hazards.md L164. The sniper/fighter spot selectors
  and the "Gap" are element-specific: Implementation and Known gaps.
- L75–80 (seekers fly straight; Missile Corvette and RocketBattery go Dumb; pursuit bombs hold heading): already on
  jamming_and_emp.md L67–75. Delete it here, keeping one line plus a link.
- L81–84 (EMP suppresses the field and the tower stays shootable; EMP Blast only from outside): already on
  jamming_and_emp.md L61–62, 123. Keep `answers_emp()` and `Field.suppress` in Implementation.
- L20–35 Turret link:
  - Already on jamming_and_emp.md *The turret link* L77–83, which covers the bonus, the stun, who is stunned, "dark group not
    stunned" and "drift-out forgotten".
  - The code side is also on `turret_group/STRUCTURE.md` *Jammer link* L44–67, which duplicates the values 0.75 / 0.9 /
    0.7 / 0.65 and 2.0 (L54, L57). Keep the values here and make STRUCTURE.md link to them.
- L42, L119–120 (sector never in Assault; never in `ENEMIES_CLEARED`): already on waves_and_layouts.md L139,
  jamming_and_emp.md L125 and L218. Keep the lint names in Spawning.
- L95 and row 13 light colours (red lit, yellow warning, off): already on attack_warnings.md L40 ("on a jamming tower: the
  field is on"). Remove the colour words; keep which state lights what.
- L94 "never cyan (shield) or violet (boost disruption)": colour meanings belong on attack_warnings.md /
  jamming_and_emp.md L37. Drop.
- L111 (difficulty moves only `link_cooldown_factor`): difficulty.md L72 already names it without values. The per-level
  values are element-specific: the second Stats table.
- Score column (60/120/80): already on scoring.md L250, 257, 262. Remove; points live only there.
- L121–122 (the hub jammer under `EnemyContainer`): already on jamming_and_emp.md L215–216. Element-specific trap: keep it
  in Spawning.

**4. History to remove.**
- Build state L13–16: 1 "Build state" line, a 4-line block, with 2 `docs/plans/` paths (L15, L16). It holds facts that
  need new homes:
  - The three sprites and their sizes, the baked lens, StateLight on the lens, and the ring drawn in code → Scene.
  - The `test_ph9_sprites.gd` gate → Tests.
  - The hub and level 1 placements (`jammed_pair` on Hard and Very Hard) → Spawning.
- Heading L20 "(Phase 20 t2)". L143 stays.
- Prose: L6 "the Phase 9 ability lock"; L33 "(Phase 20 t3)"; L56 "the Ph8 structure precedent"; L66 "the Ph6 rule"; L79
  "Phase 19"; L167 "(Phase 19)".

**5. Inbound links.**
- Anchored, outside plans/epics-done: `#variants` at docs/game-reference.md:51, :52 and
  docs/game/systems/jamming_and_emp.md:64, :192.
  - The anchor is **stable** if `## Variants` stays.
  - jamming_and_emp.md:64 ("Values of each kind are in …#variants") and :192 (the radius and delay row) point at values that
    move to Stats. Retarget both to `#stats`.
- In plans/epics-done: 1 (not checked).
- Unanchored mentions: turret_group/STRUCTURE.md, assault_levels.md, enemy-roster.md, assault.md, difficulty.md.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| encounters.md:222, 224 and the three `.tres` | `threat_cost` 3 (local), 5 (sector), 3 (pulsed) | Stats (comparison table) |
| turret_group/STRUCTURE.md:62 | "Not solved": a jammer authored as a group slot beside a shield generator gets a bubble | Known gaps |
| turret_group/STRUCTURE.md:60–61 | Linked turrets size their pools for `LINK_POOL_FACTOR` 0.65 (the smallest factor) | Implementation (link), linking |
| open_space.md:323–324 | Hub positions: SectorJammer (2260, 980), PulsedJammer (2900, 0) | Spawning, linking |
| enemy-roster.md:621 | Level 1's tower is at world x 480, after the Hacker has gone | Spawning, linking assault_levels |

Also not in the doc: all three `.tres` set `counts_toward_wave_clear = true`. Wave-clear counting is on scoring.md;
whether that page covers towers was not checked.

**7. Truth check.** All three configs and scenes were checked.
- `jamming_structure_config.tres`: `max_health` 140, `field_radius` 240, `stabilise_seconds` 0.75, cycle 0/0/0,
  `score_value` 60.
- `sector_jammer_config.tres`: 260 / 640 / 1.25 / 120.
- `pulsed_jammer_config.tres`: 160 / 300 / 0.75; cycle 0.8 / 3.0 / 2.5; 80.
- All three: `collision_damage` 0, `counts_as_escape` false, `wreck_chance` 0, `assault_drift_speed` 60,
  `link_cooldown_factor` 0.75, `link_shock_seconds` 2.0.
- `jamming_structure_config.gd` `DIFFICULTY_VALUES` `link_cooldown_factor` [0.9, 0.75, 0.7, 0.65] matches L108.
- Scenes: body circle r 28 / 42 / 28; HurtBox layer 512 / mask 65; ContactProfile mode 0 (NONE). The `Field` authors the
  same radius, stabilise and cycle values as the configs (L59 claim), with `kind &"jammer"`, `avoid_weight` 0 and
  `disables_abilities` true.
- `jamming_structure.gd`: `LINK_LINE_WIDTH` 2.0, `LINK_LINE_COLOR` (1.0, 0.92, 0.7, 0.6), `world_anchored_x` true.
- `jammer_field_art.gd`: 48 dashes, (1.0, 0.85, 0.55), alpha 0.35 / 0.1 / 0.08, fill 0.05, crawl 0.4 rad/s, flicker 0.1 s.
  The 3 px width was not checked.
- PNGs 64 / 64 / 96 px (L14). `wave_builder.gd:120` gives `640 + 2·x`.
- Every function named in Behaviour exists: `SniperBrain._candidate`/`_inside_other_hazard`, `FighterBrain._inside_other_hazard`,
  `JAMMER_KIND`, `MissileCorvetteBrain._roll_kind`, `RocketBatteryMount.pick_kind`, `EnemyOrdnance._in_lit_jammer`,
  `Hazards.jammer_at`, `HazardField.suppress`/`restart_cycle`.
- All test names and the `tests/…` paths exist.
- **Mismatches: none. New discrepancy candidates: 0.** No `*RouteActions` class, no `spin_rate`.

**8. Special: the variants.**
- There are **no variant paragraphs**: only a table (L39–43), one shared sentence naming both directories (L45–46) and a
  shared-values line (L48). Neither variant states `Its question is "…?"`.
- The gate passes today: the Variants section contains `` `sector_jammer` `` and `` `pulsed_jammer` `` in backticks (L45).
- **Trap:** `test_a_variant_asks_its_own_question_when_it_states_one` (test_enemy_docs.gd:356–358) asserts
  `_verb_for("sector_jammer") == _verb_for("jamming_structure")`.
  - So the sector jammer must **not** get a question of its own, unless it is identical to the base verb.
  - If the pulsed jammer gets a different question, the roster glance row (enemy-roster.md:55) must change in the same
    change.
- Proposed shape:
  - Two paragraphs, `` `sector_jammer` `` (…) and `` `pulsed_jammer` `` (…), each saying in words what differs: larger
    and Open Space only; a cycling field with a warning.
  - No numbers there: the values go to a Stats comparison table.
  - Either no "Its question is" line at all, or the base question repeated verbatim.

**9. Estimate.** About 140–160 lines. Effort **M**: rewriting the variants, a three-column Stats table, and moving the L75–80
rocket rules out. Risks:
- The variant-question trap above.
- Keep both directory names in backticks inside `## Variants`.
- Keep the 8 existing test names.
- The two jamming_and_emp.md anchor retargets.

---

## bonus_drone

`assault/scenes/enemies/bonus_drone/ENEMY.md`. Enemy template.

**1. Size and headings.** 95 lines, 5,320 chars. H1 "Bonus Drone — Rare medal target"; Role/Fantasy L3–4. H2s:
- Stats L8: HP, damage, speed, sprite, scene, config.
- Behaviour & Movement L21: route, no attack, scoring flags.
- Config exports L32: a default/meaning table, ending with "Read the real defaults from…" (L42).
- Spawn notes L46, Files L53.
- Open Space variant L65: a pointer to the Salvage Drone. It is not a variant.
- Design checklist (IDEAS §43) L71.

**2. Template: enemy.**
- Status and the two sentences ← L3–4.
- Design:
  - Behaviour ← L23–28 (words).
  - Telegraphs: none (gold art, row 9).
  - Counterplay: "shoot it fast".
  - Assault and Open Space ← L67 and row 11.
- Stats ← L10–17 + L34–40, merged with a Setting column. The speed and life settings are `_BONUS_DRONE_SPEED` /
  `_BONUS_DRONE_LIFE` in `level_1_director.gd`.
- Implementation › Scene, Route actions (none) and Spawning ← L46–49; Files ← L53–61.
- L65–67 "Open Space variant" becomes one line in "Assault and Open Space" with a link. Delete the heading; it is not a
  `## Variants` entry.

**3. Repeated shared rules.**
- L25–28 (no wave clear, no escape penalty): already on scoring.md *Bonus Drones* L97–105.
- L23 (freed at route end even in view): already on enemy_routes.md L75, 104.
- Row 13 (no light): already on attack_warnings.md L65.
- Row 4 (no contact box): already on health_and_armour.md L164.
- Score 500 (L25, L38, rows 10, 15): already on scoring.md L265. Remove the numbers; link scoring.md.

**4. History to remove.** No Build state, no plans pointers. L23 "Phase 15 t10", L67 "untouched by Phase 13".

**5. Inbound links.** None anchored (0); plans/epics-done 0. Unanchored mentions: heavy_gunship/ENEMY.md, game-reference.md,
scoring.md, and two in docs/enemy-rework / docs/ideas.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| jamming_and_emp.md:92, global_hazards.md:93 | It answers EMP while it flies a route; one with no route is frozen (`PROCESS_MODE_DISABLED`) by EMP Blast | Implementation (one line + link) |
| scoring.md:274–275 | Level 1 has 4 (one deep space, two planet approach, one cloud descent); about 1.2 s on screen | Spawning (link; the count stays on scoring.md or assault_levels) |

**7. Truth check.**
- `bonus_drone_config.tres`: `max_health` 1, `collision_damage` 0, `score_value` 500, `counts_toward_wave_clear` false,
  `counts_as_escape` false.
- `level_1_director.gd`: `_BONUS_DRONE_SPEED` 1120 (L218), `_BONUS_DRONE_LIFE` 4.0 (L219), `"overrun": false` (L233), and
  offsets (−680, 60) / (680, 60) (L206, 209).
- `bonus_drone.tscn`: sprite rotation π; the PNG is 32 × 32. No ContactHitBox node.
- All test names exist.
- **Mismatches: none.** Note: enemy-roster.md L650 says the builder route "ends after 4.0 s", but
  `WaveBuilder.straight_route()` runs to the screen edge (`_length_to_leave`); only the director's route lasts 4.0 s. Not a
  bonus_drone doc error.

**8. Special.** None.

**9. Estimate.** About 80–95 lines. Effort **S**. Risk: keep the 4 test names.

---

## salvage_drone

`assault/scenes/enemies/salvage_drone/ENEMY.md`. Enemy template.

**1. Size and headings.** 78 lines, 6,605 chars. H1 "Salvage Drone (Emergency Cache Drone)", which has no role after a
dash. L3–9 are intro prose with a plan pointer and director numbers. H2s:
- Shape L11: classes, body, flags, art and its provenance.
- Phases (`SalvageDroneBrain.Phase`, append-only) L20: a phase table carrying numbers.
- Payout L31. Files L38, with the tests in prose at L49. Design checklist (IDEAS §43) L54.

**2. Template: enemy.**
- The H1 needs a role: `# Salvage Drone — …`.
- Design:
  - Behaviour ← L22–27 in words (drifts, flees, warps, a hit delays the warp).
  - Telegraphs ← the ESCAPE light.
  - Counterplay ← keep hitting it during the warning.
  - Assault and Open Space ← L8–9.
  - Difficulty: none, which difficulty.md:94 already says.
- Stats ← every number in the L24–27 table and L33 (Setting = config field). Add `max_health` 120, `hazard_*`,
  `acceleration`, `max_turn_rate`.
- Implementation:
  - Scene ← L13–18.
  - Brain and phases ← L20–29.
  - The payout code ← L31–36.
  - Encounter use ← L8.
  - Tests ← L49–50.
  - Files ← L38–47.
- No home: the art provenance (L18 "drawn with a throwaway Godot script … PixelLab candidates came out as …"). It is history:
  drop it, or note "not PixelLab" in Files.

**3. Repeated shared rules.**
- L8 director numbers (an EVENT 1250 px ahead every 120–200 s, never while engaged, cleaned after 90 + 10 s,
  `engaged()` false): already on encounters.md *The Salvage Drone* L122–126 and Stats L281–284; also on open_space.md L403.
  Replace them with one Encounter use line and a link.
- L16–17 (`threat_cost` 0, never budgeted): already on encounters.md L219.
- L14–15 (contact NONE, no hitbox): already on health_and_armour.md L164.
- Row 13 (smokes from 35 %): already on health_and_armour.md Stats.
- L29 clock rule (`x -= delta`, 1e-6): a code convention (gdscript.md / tests/README.md). Keep it out of Design.

**4. History to remove.** No Build state. Plans pointer at L4 (1), with "task t10" (L4). L14 "(frozen for the art task)";
L18 provenance; L78 "a HUD idea outside this phase".

**5. Inbound links.** None anchored (0); plans/epics-done 0. Unanchored mentions: bonus_drone/ENEMY.md, game-reference.md,
encounters.md.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| open_space.md:403 | `salvage_event()`: spread 40, placement reach 780 (`reach_of()`), and the refusal reasons | Stays there; link it from Encounter use |
| squads.md:86 | It sends nothing on the squad channel | Implementation (one line) |
| `salvage_drone_config.tres` | `hazard_avoidance` 1.0, `hazard_margin` 60, `acceleration` 1200, `max_turn_rate` 8.0: in no doc | Stats |

**7. Truth check.**
- `salvage_drone_config.tres`: `max_health` 120, `idle_radius` 80, `idle_speed` 60, `perceive_radius` 700, `idle_life` 60,
  `idle_warp_distance` 1200, `flee_speed` 370, `burst_speed` 520, `burst_seconds` 1.5, `roam_radius` 1500, `escape_after`
  18, `escape_telegraph` 2, `interrupt_reset` 6, `payout_min/max` 1/2, five payout scenes.
- `salvage_drone.tscn`: body r 22.
- `salvage_drone_brain.gd`: `enum Phase { IDLE, FLEE, ESCAPE, GONE }`, `CLOCK_EPSILON` 1e-6.
- `salvage_drone.gd`: the deferred payout drawn with the brain's rng into `reward_parent` or the parent. The PNG is 48 × 48.
- L25 says "`Steering.break_contact`". The brain calls `mover.break_contact()` (`EnemyMover`), which wraps
  `Steering.break_contact`. Not a mismatch, but name the mover in Implementation.
- **Mismatches: none. New discrepancy candidates: 0.**

**8. Special.** None.

**9. Estimate.** About 90–110 lines, because the Stats table grows. Effort **S–M**. Risks:
- Keep the 6 test names, including `test_base_enemy.gd::_AUTHORED_CONTACT_MODES`.
- The H1 must gain a role.

---

## power_source

`assault/scenes/enemies/power_source/ENEMY.md`. Enemy template.

**1. Size and headings.** 101 lines, 6,662 chars. H1 "Power Source — the reactor a turret group runs on"; Role/Fantasy
L3–6; Build state L8–10. H2s:
- Stats L14: HP, damage, speed, body, sprite, scene, score.
- Behaviour L28: no brain, power, owner group, power lines, no light.
- Config exports L44, Spawn notes L57, Files L65, Design checklist (IDEAS §43) L77.

**2. Template: enemy.**
- Design:
  - Behaviour ← L30–35 (words).
  - Telegraphs ← L38–40 (lines and glow).
  - Counterplay ← L6 ("find a lane").
  - Assault and Open Space ← L20, L34–35 (drift-out).
- Stats ← L16–24 + L46–53 merged (Setting = config field).
- Implementation:
  - Scene ← L21–22.
  - The power API (`provides_power`, `add_power_provider`, `set_powered`) ← L32–39.
  - Spawning ← L59–61. Tests: none listed outside the checklist; add one. Files ← L67–73.
- No home: none. It is "On this page"-free (≤ 100 lines after conversion).

**3. Repeated shared rules.**
- L32–35 (the group goes dark at once, for good): the rule's home is turret_group/STRUCTURE.md (role L3–4); it is not
  checked whether a system page states it.
- L36–37 owner group (the group's beams spare it): who-can-hit-whom → projectiles.md L89 lists the structures. Keep only
  "it joins the group's owner group" in Implementation.
- L40 (no light, on purpose): already on attack_warnings.md L64.
- Score 80 (L24, L50): already on scoring.md L256. Remove.
- L24, L51 (`counts_as_escape` false, drift-out costs no combo): already on scoring.md L45–46.
- L52 (no wreck): the rule for structures is on wrecks_and_cover.md (not opened); the value stays in Stats.

**4. History to remove.** Build state L8–10: 1 line labelled, a 3-line block, with 2 plans paths (L9, L10); t9, t15, t18 and
t19. L34 "never restart in this phase". L52 "Phase 19 declined wreckage of structures".

**5. Inbound links.** None anchored (0); plans/epics-done 0. Unanchored: game-reference.md, assault.md.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| jamming_and_emp.md:90–92, 105–107; global_hazards.md:93 | It does **not** answer EMP. The EMP Blast module freezes it with `PROCESS_MODE_DISABLED`, so it cannot be hit for the blast's duration (an Undecided row with a discrepancies link). The doc says nothing about EMP | Design (one line) + the `> **Undecided:**` line linking discrepancies |
| encounters.md:220 + `.tres` | `threat_cost` 1 | Stats |
| turret_group/STRUCTURE.md:83, 89 | Its position (0, 0) in `assault_pair` and the level 1 clearance (28 + 34) | Spawning, linking |

**7. Truth check.**
- `power_source_config.tres`: `max_health` 150, `score_value` 80, `counts_as_escape` false, `wreck_chance` 0,
  `assault_drift_speed` 60.
- `power_source.tscn`: body r 34, HurtBox 512/65, ContactProfile mode 0. The `Glow` child is at scale 0.75.
- `power_source.gd`: `LINE_WIDTH` 3.0, `LINE_COLOR` amber (1.0, 0.7, 0.2, 0.85); `provides_power()` and
  `is_laser_blocking()` exist, with no `answers_emp()` override, so `BaseEnemy` returns false for it (no brain, no route).
- PNGs: `power_source.png` 80 px, `power_source_glow.png` 96 px.
- **Mismatches: none.**

**8. Special.** None.

**9. Estimate.** About 90–100 lines. Effort **S**. Risk: the checklist test names (3 functions in `test_turret_group.gd`) stay.

---

## shield_generator

`assault/scenes/enemies/shield_generator/ENEMY.md`. Enemy template.

**1. Size and headings.** 114 lines, 8,489 chars. H1 "Shield Generator — the dish that wraps a turret group in
bubbles"; Role/Fantasy L3–6; Build state L8–10. H2s:
- Stats L14.
- Behaviour L28: projection, ward never displaced, what a bubble does, light, lapse, tethers, lone generator, owner group.
- Config exports L52, Spawn notes L68 (with the gate tests), Files L77, Design checklist (IDEAS §43) L90.

**2. Template: enemy.**
- Design:
  - Behaviour ← L30–46 (words).
  - Telegraphs ← tethers and light.
  - Counterplay ← L5–6 (shoot the dish or the reactor; beams ignore bubbles).
  - Assault and Open Space ← drift.
- Stats ← L16–24 + L56–64 (Settings: `shield_capacity`, `shield_regen_*`, `shield_radius_margin`, plus `EnemyShield`
  `heartbeat` 0.3 / `fade_seconds` 0.3).
- Implementation:
  - Scene, Brain (`ShieldGeneratorBrain.tick`, `_make_shield`, `GeneratorShield`) ← L30–48.
  - Spawning ← L70–71. Tests ← L72–73. Files ← L79–86.
- The doc is over 100 lines today; after conversion it is borderline, so it may need On this page.

**3. Repeated shared rules.**
- L30–35, L36–37, L46 (a bubble on every other member, never a fence post, never displacing a ward; lapses when the
  generator dies or loses power): already on health_and_armour.md *Generator bubbles* L140–144. Keep the values and the API.
- L38–39 (absorbs bullets and rockets; beams bypass): already on health_and_armour.md L144 ("Beams go through bubbles") and
  *What goes past a shield*.
- L40–41 and row 9 light colours (cyan SHIELDED, off): already on attack_warnings.md L43. Remove the colour meanings.
- L47–48 owner group: who-can-hit-whom → projectiles.md. Keep one Implementation line.
- Bubble values 50 / 3.0 / 2.0 / 5.0: also in the health_and_armour.md:214 comparison table, which names the setting. The
  comparison table is allowed; this doc's Stats stays the owner.
- Score 80: already on scoring.md L258. Remove.
- EMP: jamming_and_emp.md L91, L97–98 (bubbles lapse and come back after the window). Only the light part is in the doc.

**4. History to remove.** Build state L8–10: 1 labelled line, a 3-line block, 1 plans path (L9); t9s, t15, t18. L39 "owner
choice 7". L60 "Phase 19 declined …". L70 "(t18)". L72 "§13" and "(plan §2.19)".

**5. Inbound links.** None anchored (0); plans/epics-done 0. Unanchored: turret_group/STRUCTURE.md, game-reference.md,
assault.md.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| jamming_and_emp.md:97–98, turret_group/STRUCTURE.md:58 | It answers EMP; during the window its bubbles lapse and return after it | Design (one line) |
| turret_group/STRUCTURE.md:62 | "Not solved": a jammer authored as a slot beside a generator gets a bubble | Known gaps |
| encounters.md:221 + `.tres` | `threat_cost` 2 | Stats |

**7. Truth check.**
- `shield_generator_config.tres`: `max_health` 120, `score_value` 80, `shield_capacity` 50, `shield_regen_delay` 3.0,
  `shield_regen_seconds` 2.0, `shield_reboot_seconds` 5.0, `shield_radius_margin` 8, `assault_drift_speed` 60,
  `wreck_chance` 0.
- `shield_generator.tscn`: body r 30, HurtBox 512/65, StateLight at scale 1.5; the PNG is 72 px.
- `global/components/enemy_shield.gd`: `heartbeat` 0.3, `fade_seconds` 0.3 (L43, "within 0.6 s").
- `shield_generator_brain.gd`: `arc_deg` 360, `sustain_mode` true, `SHIELD_NAME` `&"GeneratorShield"`, `TETHER_WIDTH` 2.0.
  `SupportShipBrain._make_shield` exists.
- `tests/helpers/shielded_site.tscn` exists.
- **Mismatches: none.**

**8. Special.** None.

**9. Estimate.** About 100–115 lines. Effort **S**. Risks:
- `tests/integration/test_turret_group.gd` appears as a path, `test_enemy_dual_mode.gd` bare, and 7 test function names:
  all exist.
- "§13" refers to a section marker inside the test file: reword it.

---

## heavy_emplacement

`assault/scenes/enemies/heavy_emplacement/ENEMY.md`. Enemy template.

**1. Size and headings.** 84 lines, 6,903 chars. H1 "Heavy Emplacement — a big gun platform with two independent
cannons"; Role/Fantasy L3–6; Build state L8–9. H2s:
- Stats L13.
- Behaviour L27: inherits the turret, two slots, independent aim, owner group, one light, rocket clearance, no escape/wreck.
- Spawning L43 (gdscript example). Tests L51. Design checklist (IDEAS §43) L60.

**2. Template: enemy.**
- Design:
  - Behaviour ← L34–35, 38–39 (words).
  - Telegraphs ← row 9.
  - Counterplay ← L5–6 ("break the angle").
  - Assault and Open Space ← rows 6, 12.
  - **Difficulty: missing** (see 6).
- Stats ← L15–23 (Settings: config fields, slot `turn_rate_override` 1.2, mount `fire_range`).
- Implementation:
  - Scene ← L21–22, 31–33.
  - Weapons ← L31–40.
  - Spawning ← L43–49.
  - Tests ← L51–56.
- Files: missing; add one.

**3. Repeated shared rules.**
- L36–37 owner group (its beam never burns its own hull or group mates): who-can-hit-whom → projectiles.md. Keep one
  Implementation line.
- L38–39 light states (CHARGING/ARMED/OFF), row 9 "yellow": already on attack_warnings.md L39–40. Keep "one light for both
  mounts".
- L39 power-down: the turret-group rule is on turret_group/STRUCTURE.md; the element doc keeps "both mounts".
- Score 150 (L23, row 10): already on scoring.md L263. Remove.
- L49 never in `ENEMIES_CLEARED`: the lint rule is on waves_and_layouts.md (persistent fire); keep the element line.
- Beam and burst values (L18: 1.2 s lit, 8 per round; row 9: 0.9 s, 0.4): these are mount values owned by
  defense_turret/ENEMY.md L40 and BEAMS.md. Link instead of repeating; only `turn_rate_override` 1.2 is the emplacement's own.

**4. History to remove.** Build state L8–9: 1 labelled line, a 2-line block, 1 plans path (L9); t11, t6–t8, t15, t18. L49
"(t18)". L53 "§19" (a test-file section marker).

**5. Inbound links.** None anchored (0); plans/epics-done 0. Unanchored: defense_turret/ENEMY.md, game-reference.md,
enemy-roster.md, assault.md.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| defense_turret/ENEMY.md L145–151, `turret_mount.gd` L37–40 `DIFFICULTY_LEVERS` | Its two mounts are tuned to the host's difficulty by `TurretMountBuilder.build()`; the doc has no Difficulty section. It is not in difficulty.md's "no difficulty" list (L94), which is correct | Design › Difficulty (words) + a link to the turret's mount table |
| jamming_and_emp.md:91, 97, turret_group/STRUCTURE.md:58 | It answers EMP (lowers its guns; a warning never lands) and is stunned by a killed linked jammer | Design (one line) |
| encounters.md:225 + `.tres` | `threat_cost` 6 | Stats |
| turret_group/STRUCTURE.md:85, open_space.md:322 | The slot at (180, 20) in `hub_defense_site.tscn`; the site at hub (2520, 1040) | Already partly at L49; link it |

**7. Truth check.**
- `heavy_emplacement_config.tres`: `max_health` 260, `score_value` 150, `counts_as_escape` false, `wreck_chance` 0,
  `perceive_radius` 900, `lose_radius` 1100 (row 6/7 ✓), `notice_time` 0.3, `assault_drift_speed` 60.
- `heavy_emplacement.tscn`: body r 64; BeamSlot (0, −30) variant 5, BurstSlot (0, 34) variant 0, both
  `turn_rate_override` 1.2; StateLight at scale 2.
- Mounts and projectiles:
  - `beam_cannon_mount.tscn`: `fire_range` 700, `turn_rate` 2.0.
  - `beam.tscn`: telegraph 0.9, active 1.2.
  - `burst_cannon_mount.tscn`: charge 0.4, `fire_range` 700.
  - `pulse_round.tscn`: damage 8.
- Code: `defense_turret.gd` `ROCKET_CLEARANCE` 4.0 (so 64 + 4); the base PNG is 144 px.
- **Mismatches: none.**

**8. Special.** None.

**9. Estimate.** About 90–110 lines, with Difficulty and Files added. Effort **S**. Risk: keep the 6 test function names and
the files `test_defense_turret.gd`, `test_enemy_dual_mode.gd` and `test_wreck.gd`.

---

## laser_emitter

`assault/scenes/enemies/laser_emitter/ENEMY.md`. Enemy template.

**1. Size and headings.** 63 lines, 5,186 chars. H1 "Laser Emitter — a destructible laser fence post"; Role/Fantasy
L3–6; Build state L8. H2s:
- Stats L12.
- Behaviour L26: no brain, `is_fence_post`, owned by its fence, death.
- Design checklist (IDEAS §43) L39.
- No Spawning, Tests or Files sections.

**2. Template: enemy.**
- Design:
  - Behaviour ← L28–35 (words).
  - Telegraphs ← row 9 (the fence's warning; link the fence).
  - Counterplay ← L5–6 ("the answer is the post").
  - Assault and Open Space ← row 12.
- Stats ← L14–22.
- Implementation:
  - Scene ← L19–21.
  - Spawning ← L8 (`hub_barrier.tscn`, no level).
  - Tests ← row 17.
  - Files: missing; add it.

**3. Repeated shared rules.**
- L30–31 (never shielded): already on health_and_armour.md L142 ("except fence posts") and laser_fence/STRUCTURE.md L44.
- L32–33 (the fence's beam never hurts its posts): who-can-hit-whom → projectiles.md. One Implementation line.
- L33 and rows 9, 13 light colours (yellow warn, red burn, off): already on attack_warnings.md L39–40 ("laser fences").
  Remove the colour words.
- Fence timing (row 9: the 0.9 s warning, `off_seconds` 2.5): owned by laser_fence/STRUCTURE.md and BEAMS.md. Link it, do not
  repeat it. See 7: the 0.9 is wrong.
- Score 40 (L22): already on scoring.md L247. Remove.

**4. History to remove.** Build state L8: 1 labelled line, 1 plans path; t10, t15, t18, t19.

**5. Inbound links.** None anchored (0); plans/epics-done 0. Unanchored: laser_fence/STRUCTURE.md, game-reference.md,
assault.md.

**6. Facts living elsewhere.**

| Where | Fact | Proposed home |
|---|---|---|
| `laser_emitter.gd:29` `answers_emp()` true; jamming_and_emp.md:91, 97–98 | Every EMP source reaches a post; the fence goes dark as a whole for the window and relights with a fresh warning. The doc never mentions EMP | Design (one line) + Implementation |
| encounters.md:221 + `.tres` | `threat_cost` 2 | Stats |

**7. Truth check.**
- `laser_emitter_config.tres`: `max_health` 140, `score_value` 40, `counts_as_escape` false, `wreck_chance` 0.
- `laser_emitter.tscn`: body r 18, HurtBox 512/65, ContactProfile mode 0, StateLight at (0, −24). The PNG is 40 px.
- `laser_fence.tscn`: PostA/PostB at (∓150, 0), AssaultDrift speed 60; `laser_fence.gd` `off_seconds` 2.5 (row 9 ✓),
  `drift_speed` 60 (row 6 ✓).
- **New discrepancy candidate (1):** row 9 (L53) says "The beam's 0.9 s warning line". The fence's beam is `twin_beam.tscn`
  with `telegraph_seconds = 0.8`; `laser_fence.tscn` does not override it, and `laser_fence.gd` only reads
  `_beam.telegraph_seconds`. BEAMS.md L48 gives 0.8 for `twin_beam.tscn`.
  - The same 0.9 also stands in laser_fence/STRUCTURE.md L21 and L28 and in enemy-roster.md L52.
  - The tests read the export (`_beam_export(&"telegraph_seconds")`), so they do not pin either number.

**8. Special.** None.

**9. Estimate.** About 75–90 lines, with Files, Tests and Spawning added. Effort **S**. Risks:
- The 0.9 fix touches three other docs; the alternative is a discrepancy row.
- Keep the 9 test function names and `test_laser_fence.gd`.
