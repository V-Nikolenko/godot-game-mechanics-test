# Combat and level systems: one page per shared rule, and the module documents reduced to code — completion report

Phase 3 of *Project Documentation & Development Standards Overhaul*. Plan: `docs/plans/cmy7e55mf00izo32xr8unk4rf/3-plan.md` (two review
rounds in `4-review.md`; the owner's note: write the truth of how the game works now, the weapons are reworked in a later epic). Records of moved
text: `docs/plans/cmy7e55mf00izo32xr8unk4rf/migration/`. Lookups: `docs/plans/cmy7e55mf00izo32xr8unk4rf/lookup/`. Nothing was played; the gate
and reading are all that was run (see *Known gaps*).

## What was built

| Task | What shipped |
|---|---|
| t1 | `test_docs_integrity.gd`: every page in `docs/game/systems/` has exactly one row under *Gameplay systems*, linked without `#`; pages over 100 lines have an `**On this page:**` line. Three new tests; the gate stayed at about 222 of 240 s. |
| t2 | `assault.md` split word for word into `assault.md`, `assault_levels.md` and `assault_routes.md`; the hub section of `open_space.md` got plain headings. |
| t3 | `global.md` split into `global.md`, `global_combat.md`, `global_enemy_ai.md`, `global_hazards.md`. |
| t4 | `projectiles.md` (who can hit whom, what can be shot down, what outlives a ship), new `ROUNDS.md` and `ROCKETS.md`. |
| t5 | `BULLET_POOL.md` rewritten as the pool works today (20 KB → 9 KB); `EnemyPathMover` mentions and the container text corrected in nine comments. |
| t6 | `health_and_armour.md`. |
| t7, t8 | `attack_warnings.md`; mines, beams, turret mounts, fences, twin drones, the Laser Tender left `assault.md`/`PROJECT.md` for `MINES.md`, `BEAMS.md` and the element documents. |
| t9, t9b | `hazards.md`, `wrecks_and_cover.md`. |
| t10 | `jamming_and_emp.md`. |
| t11, t12 | `destructible_parts.md`, `boss_phases.md`. |
| t13, t14 | `enemy_behaviour.md`, `squads.md`. |
| t15, t16, t17 | `waves_and_layouts.md`; the level tools guide in `assault_levels.md`; `skill_challenges.md` and `scoring.md` took over the internals page, which is deleted. |
| t18, t19, t20 | `enemy_routes.md`, `difficulty.md`, `encounters.md`. |
| t21, t22 | The hub section of `open_space.md` is short and has the recipe *Adding something to the hub*; `race.md` and `RACE_HAZARDS.md`. |
| t23 | `PROJECT.md` is a map of the code again (60 KB → 9 KB); `CLAUDE.md`, `docs/README.md`, the writing rules, the rule files and the skills lead to the pages. |
| t24 | The two lookup rounds, the truth check, the repairs below, this dossier and the *as built* section of `DECISIONS.md`. |

**Sizes, characters, before (commit `01e09660`) → after**

| Document | Before | After |
|---|---|---|
| `assault.md` | 172,450 | 50,422 (+ `assault_levels.md` 52,126 and `assault_routes.md` 15,374) |
| `global.md` | 196,005 | 60,236 (+ `global_combat.md` 48,276, `global_enemy_ai.md` 54,660, `global_hazards.md` 30,692) |
| `open_space.md` | 93,899 | 81,077 (hub text from other places moved in, the rules moved out) |
| `PROJECT.md` | 59,810 | 9,023 |
| `BULLET_POOL.md` | 20,352 | 9,160 |
| `assault-spawning-scoring-internals.md` | 22,381 | deleted |
| `enemy-roster.md` | 77,201 | 67,589 |
| `RACE_HAZARDS.md` | 7,375 | 9,895 |
| `CLAUDE.md` | 7,052 | 7,731 (98 lines) |
| `docs/game-reference.md` | 31,812 | 31,501 |
| `docs/discrepancies.md` | 12,040 | 19,181 (57 rows: 24 wrong, 30 undecided, 3 waiting for the weapon rework) |
| `tests/README.md` | 225,653 | 233,415 |
| 16 new pages in `docs/game/systems/` | 0 | 8–22 KB each, 217 KB together (`scoring.md` from phase 1 is the 17th) |
| `ROUNDS.md`, `ROCKETS.md` | 0 | 6,107 and 11,671 |

The module documents are smaller in sum, too: the old four (`assault`, `global`, `open_space`, `PROJECT`) held 522 KB; the ten that replace them hold
401 KB. The rules of play that left them now stand on the sixteen pages (217 KB together) and in the element documents.

## How it was verified

- `bash /agent/verify.sh` at the end of this task: `GATE PASS` (see *Final gate*).
- `check_move.py all` prints `moves: ok (1718 rows, 23 records)`. By fate: merged 1,493; duplicate 86; history 119; wrong 20. Per task the
  records are in `migration/t*.md`.
- `check_migration.py coverage` (phase 2's records): `coverage: ok`.
- `pointers.py all`: 53 pointers, none lead nowhere.
- `test_docs_integrity.gd` (29 tests) and `test_enemy_docs.gd` (9 tests) pass.
- The two lookup rounds and the truth check below.

## The lookup by fresh readers

Method: one agent wrote the questions from the **old** text (`git show 01e09660:…`) with the answer and the old line; a **fresh** `general-purpose` agent per
batch (no `git`, no search, no code graph, no `docs/plans/`; start at `CLAUDE.md`; page and heading named before opening; at most three pages per
question) answered them. I scored each answer against the key. Readers' notes and navigation complaints are in `lookup/r*_answers.md`. The questions
cover all 16 pages (two or more each in round 1), the pool, enemy rounds and rockets, the level tools and the hub; a third each as player, developer and
trap. One mistake of mine: the first reader of round 1 was launched with a placeholder instead of the questions; I stopped it and started a new one, so
no answer of that run is counted.

| | Questions | Readers | Found | Partly | Missed | Wrong |
|---|---|---|---|---|---|---|
| Round 1 | 44 (`round1_questions.md`) | two, 22 each | 43 | 1 (Q33) | 0 | 0 |
| Round 2 | 24 new (`round2_questions.md`) | two other, 12 each | 23 | 0 | 1 (Q24) | 0 |
| Together | 68 | four | 66 | 1 | 1 | 0 |

The plan names one reader per round; each round's questions were split between two fresh readers to keep each one's context small. The two readers of a round saw different questions. Round 2 was not repeated: 23 of 24 is above the 8-in-10 line.

**Every miss and every detour**

| Q | Result | What was wrong | Repair |
|---|---|---|---|
| R1 Q33 (why never remove a far enemy) | partly | The rule is stated firmly on `encounters.md` and `open_space.md`, but no page gives a reason; the pointer to "the idle cost tier" led to a bold opening, not a heading | The pointer now names `global_enemy_ai.md` → *The idle cost tier*. **No reason was added: none exists in the code or the old text.** |
| R2 Q24 (why a shard is announced in a second deferred call) | **missed** | The reason and the old symptom were in `assault.md` and `assault_levels.md`, not in the element document a reader opens first | Added to `big_asteroid/HAZARD.md` → *How it works* with a link |
| R1 Q26 (action on a stop, not on a time cue) | found on the third page | `enemy_routes.md` did not state the rule; it lived only in `assault_levels.md` | Rule and link added to `enemy_routes.md` |
| R1 Q2 (do not save temporary health as `max_temp / MAX_STACKS`) | found on the second page, by guess | The player page gave no pointer to the trap | A line in the *Implementation* part of `health_and_armour.md` |
| R1 Q8 (what makes a node a hazard) | second page | `hazards.md` named no contract | Link to *The hazard contract* |
| R1 Q15 (does a locked part protect itself against a level laser) | second page | The page said "from a bullet to the Plasma Nova" | Now "a bullet, a beam, the Plasma Nova or a level laser" |
| R1 Q18 (who decides stop or coast after a ram; 3.9 km) | second page | Not on `boss_phases.md`; the code text gave a length in the wrong unit | Rule added to `boss_phases.md`; "3.9 km" corrected to about 3,900 px in `global_combat.md` |
| R1 Q20 (why a weak reference) | found, reason inferred | The reason was not stated | Stated in `global_enemy_ai.md` → *SquadController* |
| R1 Q43, Q44 (recipe for the hub) | found, by luck | No page outside `open_space.md` linked to *Placed sites* or *Adding something to the hub*; `open_space.md` (80 KB) had no contents line | Links from `encounters.md`; an `**On this page:**` line on top of `open_space.md` and a list at the start of its section 3.3 |
| R1 Q24 (lint rule for ordnance in an "all gone" stretch) | found | `waves_and_layouts.md` did not name Bomber, Missile Corvette or the rule | Named, with the rule L8 |
| R1 Q35 (length of the race laser beam) | found, length only on `RACE_HAZARDS.md` | `race.md` gave only times | Row *Laser beam length* in `race.md` → Stats |
| R2 Q1 (default wait of an enemy shield) | second page | `health_and_armour.md` had a per-ship table but no default | Default stated under the shield table |
| R2 Q12 (60 s limit also for launched paths) | second page | `enemy_routes.md` omitted it | Added to the row |
| R2 Q14 (default `difficulty_mask`) | third page | `difficulty.md` and `waves_and_layouts.md` did not say | One sentence in `difficulty.md` |
| R2 Q5, Q10, Q22 | found, with a detour | The hub's `HeavyGround` is reached through the Heavy Gunship's document; the idle machine is found only by its class name; the recipe row is not named | Left. The first two are on the right pages; the third is in the recipe |

**Not repaired, noted for later:** `docs/game-reference.md` has no row for `BULLET_POOL.md` or for the hub recipe; the readers got there through
`docs/README.md` or a page link. Many `ENEMY.md` files open with *Build state* blocks that name `docs/plans/` (see the lists below). `assault_levels.md`,
`global_combat.md` and `open_space.md` have a contents line but no line numbers, so a reader pages through 50–80 KB blind.

## Truth check: 48 sampled rules against the code

Two readers took the rules page by page and proved them in the code with `file:line` (`lookup/truth_a.md`, `lookup/truth_b.md`): 75 rules in all (5–8 per
page, a little more than the 48 asked for). Result: **72 confirmed, 2 partly, 1 wrong.**

| Page | Rule | Verdict | What the code does | Repair |
|---|---|---|---|---|
| `hazards.md` → *Rocks and laser columns* | "Other enemy ships are not hurt by touching an asteroid" | **wrong** | Every enemy hurtbox accepts hazard contact (`DefenseProfile.accepts_hazard_contact` is true and no scene turns it off), so every enemy ship is hurt (`big_asteroid.tscn`, `defense_profile.gd`, `base_enemy.gd`). `projectiles.md` already said so | Page and `big_asteroid/HAZARD.md` corrected |
| `squads.md` → *Roles* | "A ship that comes closer takes the lead" | partly | Roles are sorted only on join, leave, prune and release of the lead (`squad_controller.gd`) | Two sentences corrected |
| `waves_and_layouts.md` → *Events* | "A laser column hurts only the player; ships are never hurt" | partly | `hit_mask_override` 128 is the layer of every player-side hurtbox: allied fighters die too | Page corrected; a row for the comment in `level_1_director.gd` |

Neighbouring sentences of each were searched and corrected. One more contradiction was found on the way: `health_and_armour.md` said an armoured Ram hull
refuses direct hits and, elsewhere, that direct damage ignores shields and plates; the second sentence now says what is true.

## What the records say

Read from the end of each `migration/t*.md`; condensed.

**Dropped (on purpose)**
- Phase numbers, task keys, plan paths, "IDEAS §…" tags, "retired in", "used to be" and the stories of how code was built, from every moved text (all tasks; t23 swept 34 more lines).
- One-time measurements: the cost of an idle ship tick (15 vs 22 µs), lint run times (1.07 → 0.30 s), "37 rows / 17 lines / 10 errors" of the difficulty seam gate, a frame-time measurement, an 18 px contact box example.
- The old wave-index bug as a story and the code excerpts of the internals page (the code and the numbered list say it), the pool rule of thumb for size, temporary debug snippets, the file table and the diagram of three systems.
- Per-family paragraphs that were already in the `ENEMY.md` files (routes, jammers, parts, mines): a pointer stays. The 4,900-character roster sentence and the 4,700-character parts bullet.
- Counts that were wrong or went stale: "nine configs", "all ten entity configs", "6 racers", "11 hazard folders", "sixteen rules of plan §2.16".
- "The converter's story of Level 1", the retired station's reinforcements, "36 on a rail", `EnemyPathMover`, the rail fallbacks.
- A hope without a rule ("the field exists for future challenges"), the sentence that the message channel was never play-tested.

**Corrected (the old text said wrongly)**
- Armour: "any player hit defuses it" (a torpedo takes 120 damage, a chain mine explodes); the Sniper's pierce stops at asteroids and wrecks; enemy rounds stop only at a wreck; an armoured hull is not only the Carrier and Fortress but the Dreadnought too; `can_be_repaired()` is false for four ships; the player's ram has no contact hitbox; a part resolves its own `DefenseProfile`; a ship's own weapons spare its parts only for beams, rings and the Heavy Gunship's and the Carrier's rockets.
- The Mining Laser (four documents disagreed): the first solid body decides and is not burned itself.
- Hacker Frigate `pulse_lock_seconds` is 1.0 on Very Hard; the Bonus Drone answers EMP in a mission; the Carrier's wake puffs are smaller; `RamCycle.Params.min_length` has a default.
- Squads: a Bomber in an "all gone" stretch is wrong for every ship with persistent ordnance; nine families have *Squad reactions*, none reads `ALLY_DESTROYED`.
- Waves: the climax waits at most `enemies_cleared_timeout`; shards outside a wave keep a wave −1 tally; skill challenges are started by the level's director, the combo snaps back to 1, ten configs set `counts_as_escape` to false, `boss_escort_spawned` is a sixth signal.
- Routes and difficulty: all fifteen non-boss families act only through cues; a mission depends on the level also through the Fortress, the turret pair and the jamming tower; Hard changes three more of the Sniper's values; on Easy neither boss herds you toward a danger.
- Hub: patrols exist at every difficulty (all sixteen); the derelict site's turrets and two jamming towers belong to no encounter; a hit acts while a member is searching or returning.
- Race: the track scrolls at top speed times the throttle, not at top speed; a death by hazard waits 2 s, not an instant restart; the boost pad has a section.
- Pool: dead ships' bullets are removed with the pool unless set to persist; a reused round has its scene's own speed and damage; the container is not simply the grandparent; `EnemyPathMover` is deleted (nine comments corrected).
- This task: asteroid touch, squad lead, laser columns and allied fighters, the armour/direct-damage contradiction, 3.9 km.

**Not confirmed (written without a proof, or only a person can judge)**
- Almost every page rests on reading code; nothing was played and no headless test pins most of the new statements. The four unpinned ones named most often: the pause and game-over behaviour of a skill-challenge window, the clearances of the hub (copied from the old text), the effect of every number in the difficulty table (judgement, never played), and that a rival ahead of the player cannot use a boost pad.
- The Mining Laser's one-second results come from the plan; its code was read, the measurement not repeated. Whether the Sniper, the Ram Corvette and the Bomber have "one attack per life" is not in code (only the Twin Laser Drone has it).
- Rules that rest on one page's word: "beams and rings of the boss pass the escorts" (on `projectiles.md`), no part of the four heavy ships limits the damage it accepts (read from scenes, no test).
- Marks of phases written in another form may remain in the module documents (the sweep was by pattern).

## Decisions and course changes

- The plan first proposed to split the module documents last; after review they were split first, word for word (t2, t3), and cleaned subject by subject.
- After the first plan review two scripts were rewritten, hazards and wrecks became two tasks (t9 and t9b), and the statements about the Mining Laser and the Bonus Drone were corrected. After the second review and the owner's answer, weapons are described as they work now, without *Undecided* marks, and their odd points wait in one list.
- `global.md` is no longer the single home of shared components: phase 1's decision now covers the four `global*.md` files.
- Level 1's own facts wait under *Level 1* in `assault_levels.md` for the mission page.
- The internals page was deleted by the owner's choice; four open owner questions that quoted it were reworded so that the questions stay open.
- Lookup: two readers per round, not one (context size).

## Numbers

| Value | Choice | Source |
|---|---|---|
| Pages | 16, none merged | the plan, section 1.1 |
| Contents line | on pages over 100 lines | phase 1 writing rules, now checked by the gate |
| Lookup sample | 68 questions, 4 fresh readers; 75 rules checked in code | this task |
| Gate time | about 222 s of 240 s (added check reads one folder) | `tests/README.md` → *Gate time* |

## Known gaps

- Nothing was played or seen: no number on a page was play-tested, as the old text already said.
- The readers read documents, not code; a sentence can be found and still be wrong. The truth check proved 75 rules, not every rule: 1 in 25 was wrong, so a few more wrong sentences probably remain.
- The readers' most frequent complaint is the long module pages: contents lines give anchors but no line numbers, so a reader pages through 50–80 KB.
- `docs/game-reference.md` has no row for `BULLET_POOL.md`, the hub recipe or the level tools guide.
- A few places keep phase history that no task owned (the sweep of t23 matched patterns): see *Not confirmed*.

## Open questions for the owner

All stand as rows under *Undecided* in `docs/discrepancies.md` (30 rows), grouped:
- **Difficulty and settings:** should the Settings panel say that a change waits for the next mission?
- **Score and challenges:** the group name `player` vs `players` in the survival and skill popups; whether shards pay a wave bonus; whether the first hit counts for score and for a skill challenge; whether a skill-challenge window stops on pause; whether the wave bonus waits for the whole wave; whether leftover ships count in the wave tally.
- **Levels:** whether the 240 s limit of the Fortress stretch is a rule or a safety net; whether to sort the waves of Deep Space or keep the order; what to do with `level_seed`.
- **Defences and ship modules:** whether temporary health is reduced by `damage_reduction`; whether a hull hit restarts a shield's wait; the Parry, Final Resort, Shield Overload, Engine Boost, Plasma Nova and EMP Blast texts against what they do; whether the Power Source should stay hittable under EMP Blast and the Ram Corvette be immune to zones and mines.
- **Hub:** whether a hit should wake a patrol that has not noticed you; whether anyone should react to `ALLY_DESTROYED`; whether allied fighters should take hull stress, wreck blasts and placed mines.
- **Race:** whether 10 shield charges per racer is meant; whether a graze of a race asteroid should hurt; what should follow a race; which of two things should happen when you lose the last hull in a race; the mission number of First Cup; whether the place should matter; whether a rival far ahead may use a pad.

## For the weapon rework

The owner decided that every page states what a weapon does today and a later epic reworks all weapons. That epic starts here.

**Rows** (`docs/discrepancies.md` → *Waiting for the weapon rework*, 3 rows):
1. `beam_behavior.gd` `tick()`: the Mining Laser stops at the first solid body and never burns it, so asteroids, wrecks and ordinary ships are not hurt by it.
2. `damage_multiplier` is read only by `beam_behavior.gd`: the Final Resort and the damage pickup strengthen only the Mining Laser.
3. `default.tres` `pellet_spread_deg`: the Standard gun scatters its shots by half of 60°.

**Pages and headings that describe what a weapon does** (found by searching the living documents for the weapon names of `docs/game-reference.md`):
- `docs/game/systems/projectiles.md`: *Who can hit whom*; *What can be shot down*; *Piercing*; *The Mining Laser*; *Stats* (rows of the player's shots); *Traps*; *Tests*.
- `docs/game/systems/health_and_armour.md`: *Damage types*; *Deflection and breakable plates*; *Enemy shields*; *What goes past a shield*.
- `docs/game/systems/destructible_parts.md`: *What reaches a part*. `wrecks_and_cover.md`: *What each kind of cover blocks*; *Wrecks*.
- `docs/game/systems/jamming_and_emp.md`: *Three ways to lose your tools* (a locked sub-weapon); *Hijacked rockets*; *Stats*. `scoring.md`: a homing missile that kills late.
- `docs/architecture/modules/global_combat.md`: *Armour*; *ProjectileLifetime*. `global_hazards.md`: *Lock tells*; *Seeking ordnance*; *Projectiles in fields*.
- `docs/architecture/modules/assault.md`: *Player ship*; *Projectiles & bullet pool*. `global.md`: *Autoloads*; *Ship menu*; *Pickups*. `open_space.md`: 3.1 (weapon-unlock pickups) and 3.2 (the weapon chip). These sections belong to the weapon-loadout epic.
- `docs/enemy-roster.md`: the Ram Corvette and Ally Fighter entries. `docs/game-reference.md`: *Main weapons*, *Sub-weapons*, *Ship modules*, *Pickups*. `docs/game-structure.md`: *Persistence* (`loadout.cfg`).
- Element documents that state what a weapon does to them: `ram_corvette/ENEMY.md` (*Armour*, *Stats*, *Tests*), `heavy_gunship/ENEMY.md` (*Parts*: the Sniper Shot and the flank), `dreadnought/ENEMY.md` and `space_fortress/ENEMY.md` (*Stats*, *Tests*: the Mining Laser through a hull), `twin_laser_drone/ENEMY.md` (*Stats*: HP in shots of each gun), `jamming_structure/ENEMY.md` (*Behaviour*: the homing missile), `big_asteroid/HAZARD.md`, `wreck/HAZARD.md`.
- Tests: `tests/README.md` → *The weapon-mode unlock gate*, *Loadout in tests*. Older and probably stale: `assault/DEVELOPMENT_PLAN.md`, `docs/standards/templates/weapon.md`.

## For the next phase: element documents

The next phase converts `ENEMY.md`, `HAZARD.md`, `STRUCTURE.md` and `RACER.md` files. What each repeats and what it should link to (headings scan; 33
element and weapon-family documents still name `docs/plans/` or `docs/epics-done/`, mostly in *Build state* blocks, and the readers saw them):

| Link to | Repeated in |
|---|---|
| `difficulty.md` | the *Difficulty* section of 16 files: bomber, defense_turret, fighter, gatling_interceptor, hacker_frigate, laser_tender, mine_layer, missile_corvette, ram_corvette, razor_drone, sniper, space_fortress, support_ship, swarm_drone, twin_laser_drone, turret_group |
| `enemy_routes.md` | the *On an Assault route* sections of 15 families (bomber, carrier, fighter, gatling_interceptor, hacker_frigate, heavy_gunship, laser_tender, mine_layer, missile_corvette, ram_corvette, razor_drone, sniper, support_ship, swarm_drone, twin_laser_drone); the boilerplate still names classes such as `FighterRouteActions` that do not exist (row in `docs/discrepancies.md`) |
| `squads.md` | *Squad reactions* of bomber, carrier, fighter, mine_layer, missile_corvette, razor_drone, sniper, support_ship, swarm_drone |
| `encounters.md` | the hub sections of 13 families (bomber, fighter, gatling_interceptor, hacker_frigate, heavy_gunship, laser_tender, mine_layer, missile_corvette, ram_corvette, razor_drone, sniper, support_ship, swarm_drone) |
| `health_and_armour.md` | ram_corvette (*Armour*), carrier, dreadnought, support_ship, shield_generator |
| `destructible_parts.md`, `boss_phases.md` | carrier, dreadnought, heavy_gunship, space_fortress; hazards `engine_wake` |
| `wrecks_and_cover.md` | `wreck/HAZARD.md`, `reactor_field`, dreadnought, fighter, sniper |
| `jamming_and_emp.md` | jamming_structure, hacker_frigate, space_fortress, `emp_zone`, turret_group |
| `attack_warnings.md` | the state-light and telegraph parts of about 25 files |
| `enemy_behaviour.md` | the notice, engagement and leaving parts of sniper, ram_corvette, bomber, and every brain-driven family |
| `hazards.md` | `energy_anomaly`, `gravity_well`, `gravity_field`, the asteroids (the asteroid sentence corrected here) |
| `race.md` | the six `RACER.md` files (bogomol, booster_gold, fang, isac, pacer, reacher): top speed, pads, shield charges (the 10-charge row stays open) |

Several element documents still carry wrong facts that are rows under *The document is wrong* in `docs/discrepancies.md` (Fang, Isac, Booster Gold, Bogomol, the Space
Fortress `spin_rate`, route action classes). Each of those rows has to be settled when its document is converted.

## Final gate

`bash /agent/verify.sh` ends with `GATE PASS`: GUT time 223.5 s of 240 s, all tests passed, `check_move.py all` ok (1718 rows, 23 records), `check_migration.py coverage` ok.

## Links

- Epic id `cmy7e55mf00izo32xr8unk4rf`; plan, review, audits, records and lookups in `docs/plans/cmy7e55mf00izo32xr8unk4rf/`.
- Idea `cmy68ho4g00wxqs2ygi46oxq3`; earlier phases `docs/epics-done/cmy68mrz002q7pk2xlnkzetnm/` and `docs/epics-done/cmy6kycm3006vo32xi7nityas/`.
- Last commits before this task: `ac4a2277` (the project map), `b6d2d0db` and `0bbcc06d` (the hub's map), `c170db26` (the race page), `2c8fff52` (the hub groups).
