# Combat and level systems: one page per shared rule, and the module documents reduced to code

## Summary for the owner

**What will be different.** The game does not change. Every shared rule of combat and of the levels gets one page that explains it in plain words: what happens when a ship is hit, who can hit whom, what the warning lights mean, how waves, routes and difficulty work, and so on. Today these rules are buried in three very long technical documents.

**What gets built.** Sixteen rule pages and two pages with the values of enemy rounds and rockets. The two longest technical documents are split into files named after their subject, and keep only how the code works. The project map shrinks to a real map. An automatic check makes sure that every rule page is listed in the game reference.

**Left out.** Pages about the player's own systems (overheat, dash, loadout, saves, menus) and about single enemies come later. No game behaviour, scene or art changes, also where the game looks wrong.

**Main risks.** A detail gets lost: a script compares old and new text, and every sentence that disappeared needs a written reason. A rule is written down wrongly: each one is checked against the code. A fact is kept but not found: at the end a fresh reader looks up about 60 facts.

**Found on the way: the Mining Laser does no damage to ordinary enemy ships.** It hurts only fixed structures, a Ram Corvette without its plates, the Heavy Gunship and boss parts.

**Choices for you** (the default is built unless you say otherwise):
1. Should the Mining Laser be repaired? *Default: not in this epic. It is written down as an open question; the repair would be a separate small task.*
2. About 15 more places look like mistakes in the game (for example, pausing during a skill challenge still pays its full bonus). *Default: they join the list of open questions and nothing is changed.*
3. May the pages for enemy rounds and rockets be made now, although element pages belong to a later phase? *Default: yes, because their text loses its present place.*
4. May the old page about spawning and scoring internals disappear, with its useful half moved? *Default: yes.*

## For every task

**Goal.** Rules of play for combat and levels stand on pages in `docs/game/systems/`; module documents describe only code; every fact has one home.
**No game behaviour changes.** No scene, resource value or art is edited. In `.gd` and `.tres` files only comments may change, and only those your section names. The only test whose code changes is `tests/integration/test_docs_integrity.gd` (t1).

**Order.** t1 check and writing rules → t2, t3 split the long documents → t4-t22 one subject each → t23 entry points → t24 closing lookup and report.

| Kind of text | Home |
|---|---|
| Rule of play shared by several elements | `docs/game/systems/<id>.md` |
| Behaviour, values and test traps of one element or weapon family | its `ENEMY.md`, `HAZARD.md`, `STRUCTURE.md`, `RACER.md`, `BEAMS.md`, `MINES.md`; new: `assault/scenes/projectiles/enemy_bullet/ROUNDS.md`, `assault/scenes/projectiles/enemy_rockets/ROCKETS.md` |
| Assault code | `docs/architecture/modules/`: `assault_levels.md` (spawning, clock, director, layouts, lint, dock, Level 1), `assault_routes.md`, `assault.md` (the rest) |
| Shared code | same folder: `global_combat.md` (health, armour, parts, boss machinery, lifetime), `global_enemy_ai.md` (brains, squads, lights, difficulty), `global_hazards.md` (hazards, EMP, locks), `global.md` (the rest) |
| Hub and encounter code / pool code | `open_space.md` / `docs/BULLET_POOL.md` |
| Tests that cover many things, general test traps | `tests/README.md` |
| History: phase numbers, task keys, retired tests, one-time measurements | nowhere new: the dossiers have it. Keep the *reason* when a rule needs it |

**The sixteen pages:** `health_and_armour`, `projectiles`, `attack_warnings`, `hazards`, `wrecks_and_cover`, `jamming_and_emp`, `destructible_parts`, `boss_phases`, `squads`, `enemy_behaviour`, `waves_and_layouts`, `enemy_routes`, `skill_challenges`, `difficulty`, `encounters`, `race`.

**Borders, so that nothing is told twice**
- Who can hit whom, and what can be shot down: only `projectiles`. What the light colours mean: only `attack_warnings`.
- One ship's notice, fight and engagement time: `enemy_behaviour`. Leash, search, return home, respawn, random groups: `encounters`.
- Factors per difficulty: `difficulty`. Budget and timing of random groups per difficulty: `encounters`. Points: `scoring`.
- A value of one enemy stays in its document. A system page's *Stats* holds only what the shared part owns. A comparison table is allowed where comparing is the point, and names the setting of each value.

**Form of a system page.** `docs/standards/templates/system.md`; good example `docs/game/systems/scoring.md`. Design has no class, file or node names and no numbers. *Implementation* is short: owner scripts, a link to the code description, tests. Headings are the words a reader would look for, in sentence case. Status `Implemented` unless your section says otherwise.
**Index.** Each page has exactly one row under *Gameplay systems* of `docs/game-reference.md`, linking to the page without `#`. The task that writes the page changes or adds the row.

**Truth.** The code wins. Prove each rule in the code before writing it (`tools/codegraph/q explain <Class>`, then script, scene, `.tres`); the audits name the place. Never invent. An open point is a line `> **Undecided:** ` plus a row in `docs/discrepancies.md` under *Undecided*. Remove rows you resolve. A new contradiction gets a row unless you correct it.

**Old text and line numbers.** All line numbers mean commit `01e09660`: `git show 01e09660:docs/architecture/modules/global.md | sed -n '163,298p'`. The epic's folder is `docs/plans/cmy7e55mf00izo32xr8unk4rf/` ("audit/…" below is there).

**Nothing gets lost.** Your task's areas are in `check_move.py` under its key. Before you finish, `python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py` prints `moves: ok`; the rows go into `migration/<your key>.md`.

**Links.** A page that does not exist yet is named in backticks; whoever creates it turns the mentions into links. After a change to a heading: `python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/pointers.py` lists pointers without a link that lead nowhere, and `python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py coverage` must print `coverage: ok` (correct the page or heading named in that epic's `migration/*.md`; nothing else there).
**Never edit** other records (`docs/epics-done/`, other plans, `docs/superpowers/`). Leave *Player ship*, *Autoloads* and *Ship menu* alone: the weapon-loadout epic changes them.
**Finish with** `test_docs_integrity.gd`, `test_enemy_docs.gd`, then `bash /agent/verify.sh`. Report sizes before and after, what you dropped, what you could not confirm.

## 1. Scope and approach

### 1.1 What was re-validated

The research compared the scope with the code and both reports; commit `01e09660` changed no document outside this folder, so it still holds. Phases 1 and 2 did no part of this work. Adjustments:

| Point | Decision |
|---|---|
| Number of pages | 16: one for each of the 13 index rows, and `projectiles`, `attack_warnings`, `enemy_behaviour` for the rules without a row. None is merged |
| Order of work | **Changed from the research, which proposed to split the module documents last.** They are split first, see 1.3 |
| Rounds and rockets | get `ROUNDS.md` and `ROCKETS.md` now, on the general page shape. The writing rules already plan them. Their text has to leave `assault.md`, and any other place would move it twice |
| `docs/assault-spawning-scoring-internals.md` | is deleted after its code description has moved |
| Level 1's own facts | wait together under one heading *Level 1* in `assault_levels.md`, until the mission pages are written |
| `ENEMY.md` files | receive facts that lose their place, and link repairs. They are not converted |
| Phase 1 decision "`global.md` is the home of shared components" | becomes: `global.md` and the three `global_*.md` files beside it |

### 1.2 Requirements and where they are met

| Requirement | Task |
|---|---|
| Scope 1: pages for the 13 rows | t6 health; t9 hazards, wrecks; t10 jamming; t11 parts; t12 boss phases; t14 squads; t15 waves; t17 skill challenges; t18 routes; t19 difficulty; t20 encounters; t22 race |
| Scope 2: rules without a row | t4 projectiles, t7 warnings, t13 enemy behaviour |
| Scope 3: rules leave the module documents; split; history removed; links repaired | t2, t3, then each of t4-t22; t16 for the level tools |
| Scope 3: 25 bullets of `PROJECT.md`, bosses as links | t4-t20 each their bullets, t12 the bosses, t23 the rest |
| Scope 3: `BULLET_POOL.md`, internals file, shared parts of the roster | t5; t15 and t17; t4, t9, t18, t19, t20 |
| Scope 4: discrepancies | t5 (pool, container, old path mover), t17 (internals), t19 (config count), new rows in the task that meets them |
| Scope 5: index, map, writing rules, rule files | each task for its own row; t2, t3 for moved headings; t23 for the whole |
| Scope 5: record of moved text | `check_move.py` and `migration/`, every task |
| Scope 5: check in the gate | t1 |
| Scope 5: lookup by a fresh reader | t24 |
| Idea §6: preserve knowledge, code is the truth | every task |
| Player and game-wide systems, element documents, missions, lore | later phases |

### 1.3 Alternatives rejected

- **Splitting the module documents last** (the research's proposal, to avoid moving text that is deleted soon). Then every heading that loses its phase number breaks its links twice: when its rules move and when its file is split. The records would name homes that change at the end. Moving whole blocks first is mechanical and provable: directly afterwards the script must find every sentence word for word.
- **Fewer, larger pages.** That repeats today's problem: a fact under a heading nobody opens.
- **One page per component.** Several pages for one player question.
- **All pages first, removal later.** Every rule would stand in two places for most of the epic.
- **A gate check for pointers without a link.** They have no fixed form. Turning them into links is better, because links are checked.
- **One task per page plus one for the clean-up.** The page's writer has just read the old text and knows what is left over.

## 2. Moving text: the steps and the record

Every task that moves text (t2-t23) works like this.

1. Read the rules for your page in the audit your section names, and the old text (`git show 01e09660:<path>`). Then read the current file: an earlier task may have changed it, and its text stays.
2. Write the page. Prove each rule in the code on the way; the audit's proof column says where to look.
3. Take the old text apart, passage by passage:
   - rule of play → the system page; then delete it from the module document and leave one link at the top of the code text;
   - code, recipe, editor step, trap of the code → stays in the module document, without history;
   - fact of one element → **compare first** with that element's document. Add what is missing there, under the heading that somebody working on it would open, then delete here. The audits did not make this comparison, so "already in `ENEMY.md`" is only their guess;
   - test fact → the element's document, the *Tests* part of the page, or `tests/README.md` when it covers many things.
4. Remove your bullets from *Conventions* in `docs/architecture/PROJECT.md`.
5. Cut phase numbers, task keys, "used to be", "retired in" and plan paths from headings and text you touch, also in the module document's remaining part of your subject. Keep a reason that explains today's code.
6. Repair links and pointers, change the index row, update `docs/discrepancies.md`.
7. Write the record, then run the checks.

**The record** `migration/<task key>.md`: one line that says which task it is, then the table.

```
| Page | Line | Begins with | Fate | Home |
|---|---|---|---|---|
| PROJECT | 161 | Enemy shields are a temporary resource | merged | health_and_armour.md → Enemy shields |
| global | 1039 | EMP hook | history | describes an effect that was replaced later |
```

- `check_move.py list t6` prints every sentence of t6's areas that is in no living document any more, with page and line. Nothing else needs a row.
- *Begins with* quotes the first words (8 characters or more). A row also stands for the gone sentences after it, up to the next row, but for at most 1,000 characters together.
- Fates: `merged` (the fact is there in other words), `duplicate` (that place told it already), `wrong` (that place says what is true), `history` (the last cell says why nobody needs it). The first three need `page → heading` or `page → bold opening` that exists.
- `history` is not a way out: an instruction, a trap or a value that is still true is never history.
- The script proves presence only. Read each `merged` row once more against the new sentence.
- When a later task changes a home that an earlier record names, it corrects that record.

The script was tried in a copy of the project: eight sentences cut from `PROJECT.md` were all reported; a heading that does not exist, an empty reason and one row for 8,000 characters were refused.

## 3. The check and the writing rules

`tests/integration/test_docs_integrity.gd` compares the files of `docs/game/systems/` with the rows under *Gameplay systems* of `docs/game-reference.md`.

- A function `_system_page_messages(text: String, pages: PackedStringArray) -> Array[String]`, in the style of `_reference_messages()`: it takes the index text and the page names, and returns messages. It uses the existing `_tables()` and `_one_link`; no second Markdown reader.
- Errors: a page without a row in that section; two rows for one page; a row that links to a heading of a system page (`game/systems/x.md#y`), because the comparison of statuses works only without `#`.
- No error: a row of that section that leads elsewhere, with or without `#`.
- Cost: one folder listing and one table. The file takes about one second alone; GUT time of the whole suite is about 222 of 240 s.

Tests, each with the message it must produce:

| Test | Cases |
|---|---|
| `test_every_system_page_has_its_row` | the real index and folder; the listing must not be empty |
| `test_a_system_page_without_exactly_one_row_fails` | no row; two rows; the only row has an anchor; the only row stands under another section |
| `test_system_rows_that_must_not_fail` | one good row; a row into a module document with an anchor |

**Writing rules** (`docs/standards/documentation.md`):
- Section 3: a page longer than 100 lines has, after *Concepts*, a line `**On this page:** ` with links to its main headings. Add the line to `docs/standards/templates/system.md` too.
- Section 10: every page in `docs/game/systems/` has one row under *Gameplay systems*, linked without a heading; the gate checks it.

**Skill.** `.claude/skills/game-documentation/SKILL.md`: the new messages in the table of *Check links*, and the sentence in *Find missing or outdated documents* that says which sections are compared with the code. The header comment of the test says what it checks now.

## 4. Splitting the module documents

Common to both parts:

- Move whole blocks as they are; change headings and links, nothing else. No sentence is reworded, no history removed: the tasks after this one do that.
- New files stand beside the old ones in `docs/architecture/modules/`. Each begins with a title, two sentences on what it holds, a link back to the page it came from and a line `**On this page:** `. Moved `###` headings become `##`, moved `####` become `###`.
- Where a block left, the old page keeps nothing but a row in a short table *Where the rest is* near its top (subject → file). No stubs per heading.
- Repair in the same change: links with a heading (the gate finds them), pointers without a link (`pointers.py`), whole-page links whose text means a moved subject (search for the file name), `.claude/rules/`, `docs/game-reference.md`, `docs/standards/`, `tests/README.md`, the table in the documentation skill, `docs/README.md`, phase 2's records.
- **Proof:** `check_move.py all` prints `moves: ok` with only the rows for lines that changed because of the split (links in *Links*, directory maps, intros). Section 4.3 has the checks.

### 4.1 `assault.md` and `open_space.md`

| Old heading in `assault.md` (lines) | New place |
|---|---|
| *Wave / spawn system* (128-170) | `assault_levels.md` → *Spawning* |
| the same, from the `BaseEnemy` bullet (171-219) | `assault.md` → *Enemies*, new sub-heading *BaseEnemy* |
| *The level clock (…)* (220-251) | `assault_levels.md` → *The level clock* |
| *Enemy routes — the drawn-path data and its math (…)* (252-271) | `assault_routes.md` → *Route data* |
| *Flying a route — …* (272-297) | `assault_routes.md` → *Flying a route* |
| *Cues and route actions — …* (298-382) | `assault_routes.md` → *Cues and route actions* |
| *Route spawning — …* (383-410) | `assault_routes.md` → *Route spawning* |
| *Asteroids, allies and the Bonus Drone on routes (…)* (411-426) | `assault_routes.md` → *Asteroids, allies and the Bonus Drone* |
| *Levels are layouts — how to draw one (…)* (427-442) | `assault_levels.md` → *How to draw a level* |
| *Level layouts — …* (443-484) | `assault_levels.md` → *Layouts and the compiler* |
| *Difficulty variants of a layout and the mission difficulty (…)* (485-536) | `assault_levels.md` → *Difficulty variants*; the part "Level 1's variants" → *Level 1* |
| *Layout lint — …* (537-613) | `assault_levels.md` → *Layout lint*; Level 1's budget table → *Level 1* |
| *The timeline dock — …* (614-662) | `assault_levels.md` → *The timeline dock* |
| *Levels & director* (1019-1134) | `assault_levels.md` → *The level director*; the blocks about Level 1 (its sections, the layout file, the patterns, the Hacker Frigate, the gates, the climax) → *Level 1* |
| the container wait under *Enemies* (1278-1297) | `assault_levels.md` → *The level director* |
| everything else | stays. Headings lose their phase numbers: *Mines and the Mine Layer*, *Enemy energy weapons*, *Turrets and the turret mount*; the others keep their names |

`open_space.md`: only section 3.3 (249-359) changes. Its heading, today a list of ships, becomes *3.3 Enemies in the hub*. Its text gets `####` headings in place, without moving anything: *Patrols* (251-273 and 281-304), *Placed sites* (275-279), *Adding something to the hub* (306-319), *Where groups appear* (321), *The encounter director* (323-353), *Tests of the encounters* (354 and 358), *Cleanup and respawn* (355), *The Salvage Drone* (356), *Squad channel* (357). Where the order of the text does not allow one heading for two blocks, repeat no heading: move the smaller block to its fellow.

Sizes afterwards, about: `assault_levels.md` 47,000 characters, `assault_routes.md` 22,000, `assault.md` 104,000.

### 4.2 `global.md`

| Old heading in `global.md` (lines) | New place |
|---|---|
| *Health* (163-177) | `global_combat.md` → *Health* |
| *Hurtbox / Hitbox* (178-229) | `global_combat.md` → *Hurtbox and hitbox* |
| *Armour that deflects bullets …* (230-261) | `global_combat.md` → *Armour* |
| *Enemy shields* (262-298) | `global_combat.md` → *Enemy shields* |
| *Destructible parts of a large enemy* (299-354) | `global_combat.md` → *Destructible parts* |
| *Boss phase ladder* (355-389) | `global_combat.md` → *Boss phase ladder*; the `ShieldSector` text (365-372) → its own heading *Shield sector* |
| *Boss reinforcements* (390-435) | `global_combat.md` → *Boss reinforcements* |
| *Capital-ship ram* (436-457), *exhaust trail* (458-473) | `global_combat.md` → the same names, without the bracket |
| *CollisionLayers* (474-501), *DefenseProfile* (502-523), *ContactProfile and ContactBlast* (524-562) | `global_combat.md`, same names |
| *SquadController* (563-618) | `global_enemy_ai.md` → *SquadController* |
| *AnchorIdle* (619-683) | `global_enemy_ai.md` → *AnchorIdle* |
| *StateLight* (684-729), *AttackController* (730-756) | `global_enemy_ai.md`, same names |
| *SquadComms* (757-794), *IdleProfile* (795-827) | `global_enemy_ai.md`, same names |
| *Enemy AI* (828-1001) | `global_enemy_ai.md` → *Enemy AI* for 828-920, then own headings: *EnemyWorld* (921), *Target and line of sight* (932), *Going round cover* (946), *EngagementBudget* (960), *BurstClock* (976), *DubinsPath* (988) |
| *Hazards* (1002-1071) | `global_hazards.md`, own headings: *The hazard contract* (1002), *Hull crushing* (1019), *How enemies feel and avoid hazards* (1021), *Laser wall segments* (1025), *How players feel hazards* (1027), *Boost disruption* (1037), *EMP* (1039-1041), *Ability lock* (1043), *Lock tells* (1063), *Seeking ordnance* (1065), *Projectiles in fields* (1067), *Tests* (1029-1035, 1069) |
| *ProjectileLifetime* (1072-1099) | `global_combat.md` → *ProjectileLifetime* |
| *Shield* (1100-1112), *DamageReaction* (1113-1127) | `global_combat.md` → *Shield*, *DamageReaction* |
| *Enemy difficulty: …* (1400-1527) | `global_enemy_ai.md` → *Enemy difficulty* |
| everything else, also *`ShipConfig` and per-instance config resources* | stays. *5. Integration recipes* keeps its heading and becomes the list of components with a link to each recipe |

`global/enemy_ai/enemy_difficulty.gd` names the old heading in a comment: correct the comment only.
Sizes afterwards, about: `global_combat.md` 44,000 characters, `global_enemy_ai.md` 54,000, `global_hazards.md` 28,000, `global.md` 70,000.

### 4.3 Checks after a split

- `check_move.py all`: `moves: ok`. A sentence outside your own areas that is reported was damaged: restore it.
- `check_migration.py coverage`: `coverage: ok`. About 150 rows of phase 2 name places in these files; change the page and heading in the last column, nothing else.
- `pointers.py` lists nothing except lines it listed before (four false alarms).
- `grep -rn "Phase [0-9]\|Ph[0-9]" ` over the **headings** of the split files finds nothing.
- `test_docs_integrity.gd`, then the gate. No rule file grows past 40 lines or 4,000 characters.

## 5. The pages, one subject at a time

### 5.1 Projectiles, enemy rounds and rockets

**Page** `projectiles` (new index row, *Projectiles*: which shots hit whom, what can be shot down and where shots end). Rules with proof: audit/combat.md, section 2.2.

**Owns:** the table who can hit whom; what can be shot down and how; what stays when its owner dies; where a shot ends; pierce; friendly fire by enemy rockets.
**Not here:** damage per round or rocket; what armour does with a shot (`health_and_armour`); the hijacking of rockets (`jamming_and_emp`).

**New family pages**, general page shape (status line, two sentences, *Design*, *Stats*, *Implementation*):

| Page | Takes |
|---|---|
| `assault/scenes/projectiles/enemy_bullet/ROUNDS.md` | roster table *Enemy Rounds* (808-838), `assault.md` 849-860: the family, its values, who fires which |
| `assault/scenes/projectiles/enemy_rockets/ROCKETS.md` | roster *Enemy rockets* (851-888) and the 5,300-character paragraph `assault.md` 862: kinds, values, impact and blast, arming, cover, tests |

Bomb facts go to `bomber/ENEMY.md`, the torpedo's to `dreadnought/ENEMY.md`. `assault.md` → *Projectiles & bullet pool* keeps the player's bullet, `_launch()`, the despawn boundaries and one line per enemy family with its link. The text about the Hacker's dart (line 864) waits for the jamming task. *CollisionLayers* (474-501) stays in `global_combat.md` and is the reference for layers. The roster links to the two pages. The index rows *Enemy rounds* and *Enemy rockets* change. The writing rules name both pages as "later": make them links. `PROJECT.md` bullets: 146, 151.

**Correct while moving:** "any player hit defuses it" is wrong for the energy torpedo (120 damage) and the chain mine (a shot sets it off).
**Undecided:** the Mining Laser. `beam_behavior.gd` ends its beam at the first solid body and leaves that body out of its targets, so Fighters, Gatlings, Snipers, Bombers, drones, Corvettes and the other plain ships take nothing; only bodies that answer `is_laser_blocking()` with false are burned. Confirmed in the engine during research. Widen the existing row about asteroids: one cause, one row.
**Keep these traps:** a persisting projectile needs its own lifetime; `free_when_offscreen()` is opt-in because allies pool the same bullet; spare a host on the `HitBox`, not in the projectile's handler; a slower round needs its lifetime derived again and a row in the sweep test; a new layer-1 enemy body without `is_laser_blocking()` false cannot be burned.

### 5.2 The bullet pool page

`docs/BULLET_POOL.md` keeps its path and becomes the description of the pool as it is, about half as long: what a pool is, taking and returning a round, reset, the container, `cancel_active()`, outliving the owner, picking a round, use from a ship, failure cases, physics safety, tests. One example, each fact once ("double `expired`" is told three times today, the summary repeats everything). No copied code from `bullet_pool.gd`. Sources: the whole file; `global.md` 1072-1099, where 1092-1098 (container, persistence, empty pool) move here and the rest stays under *ProjectileLifetime*; `PROJECT.md` bullet 196. The audit's list: audit/combat.md, sections 1c, 3 (D1-D3) and 4.
The page links to `projectiles` for what outlives its owner, to `ROUNDS.md` and `ROCKETS.md` for values.

**Correct** (read `bullet_pool.gd` and `enemy_bullet.gd` first):

| It says | True |
|---|---|
| a dead ship's bullets finish their flight | they are removed with the pool, except where `persist_after_owner_death` is set |
| a reused round gets speed 250, ends on `screen_exited`; `_idle.has` guards | `reset()` restores the scene's own values, `ProjectileLifetime` ends the round, `_active.has` guards |
| pools sized for a rail cadence; the station's reinforcements | both are gone |
| the connection is a permanent lambda | a bound method, disconnected when the round is handed over |
| `EnemyPathMover` | deleted |

**Discrepancy rows to resolve,** comments only, no code: the old path mover in the comments of `base_enemy.gd`, `big_asteroid.gd`, `arena_camera.gd`, `level_director.gd`, `enemy_mover.gd`, `enemy_brain.gd`, `enemy_route.gd`, `test_attack_patterns_forward.gd`, `test_enemy_brain_contract.gd`; "the container is the grandparent" in `fighter.gd`, `gatling_interceptor.gd`, `sniper.gd`, `bomber.gd`, `mine_layer.gd`, `missile_corvette.gd`, `defense_turret.gd`, `encounter.gd`, the Fighter's `ENEMY.md` and wherever `PROJECT.md` still says it. True: the `container` export, then the nearest ancestor in group `projectile_container`, and only then the grandparent. **Keep the instruction in every comment that a pool is a direct child of the ship's root**; in the race the fallback really is used (`racer_weapon.gd` is right). Before rewording a comment read the code below it: say what it does today. `test_no_rails.gd` must stay green and is not touched. A comment-only change is proved by `git diff`: no other line differs.
**Keep these traps:** `cancel_active()` shrinks the pool for good; a rocket's `expired` comes two physics ticks after its end; a lingering boss must silence its weapons itself; ordnance that persists holds an "all enemies gone" section open.

### 5.3 Health, armour and shields

**Page** `health_and_armour` (existing row *Health, armour and shields*). Rules with proof: audit/combat.md, section 2.1. No page tells this from the player's side today.

**Owns:** the order in which the player takes a hit; shield charges and their return; temporary health; the moment without damage after a hit; what the sideways roll protects from; enemy health and smoke; damage types and what accepts them; deflection and breakable plates; enemy shields and what goes past them; generator bubbles; contact damage and its modes.
**Stats** only for shared values (0.5 s after a hit, charges, their return, temporary health). The table of enemy shields compares six ships and names each setting. The numbers of Overclock and the other modules stay with the modules.

**Sources and what stays as code:** `global_combat.md` → *Health*, *Hurtbox and hitbox*, *Armour*, *Enemy shields*, *DefenseProfile*, *ContactProfile and ContactBlast*, *Shield*, *DamageReaction*; `assault.md` → *BaseEnemy* (old lines 171-219), whose test sweeps go to `tests/README.md` → *What a new enemy owes* when they are not there. `PROJECT.md` bullets 104, 135, 161.

**Correct:** no player scene has a contact `HitBox` (only the Ally Fighter has one), so "the player's ram is absorbed by a shield" is wrong; an `EnemyModule` does apply a `DefenseProfile`; armoured for life are Carrier, Space Fortress **and** Dreadnought.
**Undecided, new rows:** damage reduction is worked out before temporary health, so it spares that too, against the comment in `player_base.gd` and the ship module page; only losing a charge restarts the 5 s clock, a hull hit does not, against the header of `shield_component.gd`; the Parry module's text promises to negate all damage, but a shield charge is spent first.
**Keep these traps:** save `stack_hp`, never `max_temp / MAX_STACKS`; `amount_changed` fires on every call; a contact box copies `scale` and uses `CONTACT`; never shrink a hurtbox to make armour; a target that deflects answers `deflects_hit()` or `is_armored()`; never ask an `ArmorPlate` out of curiosity, the question damages it; plates sit under `Plates`, never directly under the root; a shield cannot cover an `ArmorPlate`; `set_vulnerable()` is deferred in a physics callback.

### 5.4 Attack warnings, and the mines

**Page** `attack_warnings` (new row, *Attack warnings*: the lights, lines and blinks that announce an attack). Rules with proof: audit/combat.md, section 2.3.

**Owns:** the table of light colours and their meaning, with the exceptions (explosive wreck, Hacker during its pulse); who has no light; a feint shows yellow only; guns that aim again never go white; the other signs (beam lines, ring outline, ram lane, blinks and circles of mines, bombs and warheads, opening doors); warnings get shorter with the difficulty but never vanish. Links to `difficulty` for the factors, to `BEAMS.md` and `MINES.md` for times.
**Code** stays in `global_enemy_ai.md` → *StateLight* and *AttackController*: scenes, sizes, how to scale a light, tests. `PROJECT.md` bullet 228. The `ENEMY.md` files that explain the colours themselves are not edited now; the next phase replaces that text by a link.

**Mines** (old `assault.md` 872-922, `PROJECT.md` bullet 263): no system page. Compare each fact with `assault/scenes/projectiles/enemy_ordnance/mines/MINES.md`, `mine_layer/ENEMY.md` and `minefield/HAZARD.md`, add what is missing, and leave three lines with links in `assault.md`. The disruption of the player's boost by the pulse mine and the EMP mine belong to `jamming_and_emp`: keep the mine's values in `MINES.md`.
**Keep these traps:** a pooled mine registers as a hazard in `launch()`, not on entering the tree; never name `EnemyMine` inside `enemy_mine.gd`; mines never stand in a section that waits for all enemies to be gone.

### 5.5 Energy weapons, turrets and structures

No system page. `assault.md` holds 23,000 characters and `PROJECT.md` bullet 304 another 11,700 about beams, turrets, turret groups, generator, emplacement, fence, twin drones and Tender, and all of these have documents.

| Old text in `assault.md` | Home |
|---|---|
| *Enemy energy weapons* (923-951) | `BEAMS.md`; `EnergyHitScan` stays as code; whom a beam hits is a rule of `projectiles` |
| `DefenseTurret`, its brain, `TurretMount` (952-970) | stays as code, under *Turrets and the turret mount* |
| mount art, burst, wall, beam, battery, ring mounts (971-975) | one table of mounts in `defense_turret/ENEMY.md`; code notes stay |
| groups and power source, generator, emplacement, fence, twin drones, Tender (976-981) | `turret_group/STRUCTURE.md`, `shield_generator/ENEMY.md`, `heavy_emplacement/ENEMY.md`, `laser_fence/STRUCTURE.md`, `twin_laser_drone/ENEMY.md`, `laser_tender/ENEMY.md` |
| `AssaultDrift`, tests (985-990) | stays |

Bullet 304 is split over the same homes. Compare line by line; most of it is there already.
**Keep these traps:** a beam has one clock, its owner's `tick()`; a brain with a beam overrides `on_emp_started()`; `line_clear()` goes into `can_fire`, never into `tick()`, or route cues stop firing; naming `HullReach` from energy weapons closes a script cycle that fails the import, use `ShapeGap`; `laser_tender.gd` names neither `RouteFollower` nor `WaveManager`; each gun checks its own line, batteries and torpedo tubes fire past cover.

### 5.6 Hazards, wrecks and cover

**Two pages.** Rules with proof: audit/combat.md, sections 2.4 and 2.5.

`hazards` (existing row) **owns:** pull, swirl, slow and hull stress for both sides; how pulls and slows add up; what bends in a field; asteroids and level lasers as dangers; that the four heavy ships are hit at the hull's edge, once per blast; how enemies avoid hazards by their own nerve, ignore them during a committed attack, and avoid nothing on a level route; bait. The EMP zone and jamming fields link to `jamming_and_emp`.
`wrecks_and_cover` (existing row, linked to the wreck's document today) **owns:** what leaves a wreck; the table what each kind of cover blocks; explosive wrecks; hull pieces; the heavy ships crush wrecks; who uses cover and who holds fire behind it; how guided rockets go round it.
Values stay in the `HAZARD.md` files; `wreck/HAZARD.md` keeps its values and pieces and links to the page.

**Sources:** `global_hazards.md` (except boost disruption, EMP, locks and seeking ordnance); `global_enemy_ai.md` → *Target and line of sight*, *Going round cover*; `assault.md` → *Hazards* (1135-1214); the roster's *Hazard profile and wrecks* (711-757), whose text on the four heavy ships is the best wording there is; `PROJECT.md` bullets 236, 253. The roster keeps its comparison table and links to the pages for the rules.

**Correct:** the table lacks six ships (Mine Layer, Hacker Frigate, Hacker Disruptor, Laser Tender, Twin-Laser Drone, Salvage Drone: take the values from their configs); "the nine configs carry the values" (write no count); the Heavy Gunship's hull is solid for the player, the other three are not.
**Undecided, new row:** allied fighters take no hull stress, no wreck blast and no placed mine (`hazards.gd` `pulse_damage()` reads only groups `enemies` and `player`), though beams and rocks hurt them.
**Keep these traps:** a runtime hazard is attached deferred through `spawn_into()`; a wreck kept inside a heavy hull is crushed, so a test frees the crusher; hazards in tests need `add_child_autofree`, the registry is static; switching `monitorable` on an overlapping area reports nothing, switch the shape too; a ship with mass sets `hazard_fine_drift`.

### 5.7 Ability jamming and EMP

**Page** `jamming_and_emp` (existing row *Ability jamming and EMP*, linked to `PROJECT.md` today). Rules with proof: audit/combat.md, section 2.6.

**Owns:** the three effects on the player (ability lock, boost disruption, EMP) in one table: what stops, what never does, where from, how long, what is shown; jammer kinds and their fields; guided rockets fly straight in a lit field; the turret link; EMP on enemies, on route ships and bosses; sources of EMP and what each reaches; hijacked rockets and the ways out.
**Values:** shared ones on the page; per jammer, mine, zone or frigate in their documents.

**Sources:** `global_hazards.md` → *Boost disruption*, *EMP*, *Ability lock*, *Lock tells*, *Seeking ordnance* (old 1037-1066; line 1039 describes an effect that was replaced, keep only its sentence on the `emp_changed` clock); `assault.md` 864 and 982-984 (Jamming Structure, Hacker Frigate, variants) → `jamming_structure/ENEMY.md`, `sector_jammer`, `pulsed_jammer`, `hacker_frigate/ENEMY.md`, `hacker_disruptor`, `emp_zone/HAZARD.md`; `PROJECT.md` bullet 361 (7,800 characters); the paragraph "EMP on structures" at the end of *Enemy difficulty* in `global_enemy_ai.md`, which is not about difficulty (its line belongs to the difficulty task's record; tell it in your report if you move it). The index row *Hijack pulse* leads to `hacker_frigate/ENEMY.md`.

**Correct:** `pulse_lock_seconds` of the Hacker Frigate is 1.0 on Very Hard, not always 0.
**Undecided, new rows:** EMP Blast switches off enemies that do not answer EMP (Power Source, Bonus Drone), so they cannot be hit for its duration; the Ram Corvette is immune to EMP Blast but not to EMP zones and mines.
**Keep these traps:** all lock clocks count down with `x -= delta` and end at `x <= 1e-6`; a jammer in the hub is a child of `EnemyContainer`, never of `TacticalSpace`; no EMP and no sector jammer in Assault levels (lint L13); a brain with a beam overrides `on_emp_started()`.

### 5.8 Destructible parts

**Page** `destructible_parts` (existing row). Rules with proof: audit/combat.md, section 2.7.

**Owns:** parts have their own health; what a hit on a part does to the ship; locked parts; wreckage that stays and blocks nothing; what reaches a part (bullets and rockets through the hull, map-wide effects, blasts at the nearest open part); which ships are built this way. The health of single parts belongs to the four `ENEMY.md` files: check that it is there.

**Sources:** `global_combat.md` → *Destructible parts* (tree, exports, API stay); `assault.md` → *Enemies* (old 1215-1277): the roster paragraph with its 4,900-character sentence becomes a link to the game reference; the two boss paragraphs go to `space_fortress/ENEMY.md` and `dreadnought/ENEMY.md` after comparing; two rules stay with the code of the boss's death (the boss frees itself, not the death sequence; the explosion hangs on the host); *Per-instance config resources* stays. `PROJECT.md` bullet 169 (4,700 characters), which also holds facts of the Heavy Gunship and the Carrier.
**Keep these traps:** parts sit under `Modules`, never directly under the root; `set_vulnerable()` is deferred in a physics callback; `max_health = 0` means the part cannot be destroyed; never write to what `load()` returned, tests of variant scenes use `privatise_config()`.

### 5.9 Boss phases and reinforcements

**Page** `boss_phases` (existing row *Boss phases and reinforcements*). Rules with proof: audit/combat.md, section 2.8.

**Owns,** each under its own heading: the ladder (one way, in order, one hit may pass two steps, each step changes at least two things) with a table of the four ships' ladders and settings; reinforcements (doors warn first, a wrecked bay launches nothing, the cap, escorts die with their ship); the ram; the exhaust wake; what happens when a boss dies. Points for escorts: `scoring`.
**Sources:** `global_combat.md` → *Boss phase ladder*, *Shield sector*, *Boss reinforcements*, *Capital-ship ram*, *exhaust trail* (old 355-473). The generator bubble as a rule is on `health_and_armour`.
**`PROJECT.md` → *Per-entity behaviour docs* (403-441):** becomes a list of where the documents are, without descriptions of bosses. The remark that the level waits on the container's child count, so a wreck holds its section open, belongs to `assault_levels.md` → *The level director*. Boss facts are compared with `space_fortress/ENEMY.md` and `dreadnought/ENEMY.md` first.
**Keep these traps:** `RamCycle.Params` has no defaults, and a ship with a braking limit calls `halt()` or coasts for kilometres; wake points come from methods, not lambdas, and `reset()` runs while the engines are off; two ladders on one ship need two drivers (the Dreadnought has a hull ladder and an engine ladder).

### 5.10 Enemy behaviour

**Page** `enemy_behaviour` (new row, *Enemy behaviour*: when enemies notice the player, how long they fight and when they leave). Rules with proof: audit/combat.md, section 2.10.

**Owns:** idle, notice, fight and let go of one ship in Open Space; sight and what blocks it (link to `wrecks_and_cover`); no idling in Assault; the time limit of a ship flying on its own in Assault, and that a started attack is finished first; that a ship cannot stay outside the arena; breaking contact; ships on a route are the exception (link to `enemy_routes`). One table compares notice range, let-go range and time limit per family, with the settings; the values stay owned by the configs. Leash, search and return home are rules of `encounters`: one sentence and a link.

**Sources:** `global_enemy_ai.md` → *AnchorIdle* (old 619-683), *Enemy AI* (828-931), *EngagementBudget*, *BurstClock*, *DubinsPath* (960-1001); `assault.md` → *Enemy AI in Assault* (663-704: provider and corridor stay). `PROJECT.md` bullets 141, 204, 214, 222. Microsecond figures of the idle cost go to `tests/README.md` or are history. The ally hooks (repair, tow) stay as code; the rule is in `support_ship/ENEMY.md`.
**Correct:** `can_be_repaired()` is false on Support Ship, Carrier, Space Fortress and Dreadnought.
**Keep these traps:** `max_turn_rate` turns only the sprite, a curved path is the brain's work with `Steering.turn_toward()` from the **current** velocity; only the mover writes velocity and rotation; a brain decides only in its `tick()`; sight tests wait a physics frame after placing bodies.

### 5.11 Squads and messages

**Page** `squads` (existing row *Squads and messages*). Rules with proof: audit/combat.md, section 2.9.

**Owns:** roles in a group (who leads, flanks, waits; who may attack); a formation is only where ships appear; messages: who sends what, how long it lives, who reacts; one reaction per kind at a time, fewer on Easy; what survivors do when their group breaks. Messages exist only inside one hub encounter.
**Sources:** `global_enemy_ai.md` → *SquadController*, *SquadComms*, *IdleProfile* (old 563-618, 757-827); `assault.md` old 705-803, the paragraphs about Razor Drone, Swarm Drone, Sniper, Bomber, Ram, Corvette, Support Ship, Fighter, Gatling and `COVER`: facts of one ship, compare with its `ENEMY.md`, then remove; the times of Level 1's corvettes and support ships go to `assault_levels.md` → *Level 1*. That the Bomber never stands in a section that waits for all enemies to be gone is kept once, in `assault_levels.md` → *The level director*. `PROJECT.md` bullets 114, 115, 210. Idle motions per family are in the `ENEMY.md` files.
**Undecided, new row:** the message that an ally was destroyed (`ALLY_DESTROYED` in `squad_comms.gd`) is sent and nobody reads it.
**Keep these traps:** members hold the only strong reference to their board, the wave manager keeps a weak one; pass `Side` and `Role` as `int`.

### 5.12 Waves and level layouts

**Page** `waves_and_layouts` (existing row). Rules with proof: audit/level.md, section 2.1.

**Owns:** a mission is a list of stretches; the three ways a stretch ends; the clock moves waves on, not the player's kills; waves start in list order; what "all enemies gone" counts (rounds and mines too) and that it never waits for ever; what happens to ships and waves left over; events (laser columns, laser wall, skill challenges, Bonus Drones); where a ship appears; how a mission ends; the author's rules (what must not stand in a stretch that waits for all to be gone). Wave bonus: `scoring`.

**Sources:** `assault_levels.md` → *Spawning*, *The level clock*, *The level director* (old `assault.md` 128-170, 220-251, 1019-1134, 1278-1297); `docs/assault-spawning-scoring-internals.md` lines 1-136: its numbered list of one spawn (2.3) is the clearest text, it goes to *Spawning*. **Leave the file in place**; the skill challenge task deletes it. Level 1's own facts stay together under *Level 1*; the converter's story there is history. `PROJECT.md` has no bullet for this task.

**Correct:** the climax does not wait until the container is empty, it waits at most `enemies_cleared_timeout` (10 s in the last stretch) and then removes what is left.
**Undecided, new rows:** the Space Fortress disappears after 240 s and the mission goes on; in `deep_space` the wave of 3.5 s stands before those of 2.0 and 3.0 s, so all three start at 3.5 s without their stagger, while lint and dock show the earlier times; `AssaultLayout.level_seed` is read by nothing.
**Keep these traps:** a new script that spawns ships seeds them before `add_child()` and is listed in the determinism test; a pickup sent through the wave manager counts as an escape; compiled formations are shared, so a director duplicates them; `section_loaded` is emitted before any spawn of the new section.

### 5.13 The level tools: layouts, lint and the timeline dock

No system page: these are tools. `assault_levels.md` → *How to draw a level*, *Layouts and the compiler*, *Layout lint*, *The timeline dock* (old `assault.md` 427-484 and 537-662) become a guide somebody can follow without knowing the phases: first how to draw a level, then the parts, then the lint table with what each rule wants, then the dock. Remove timings of old versions and retired sources; keep "never seen by a person" where it is still true. `PROJECT.md` bullets 89, 95, 99 are compared and dropped. `assault/scenes/levels/edelia/1/level_1_budget.tres` names the old heading in a comment: correct the comment only. Link to `waves_and_layouts` for the rules of play.
Traps and gaps to keep (audit/level.md, section 6): the lint does not check that a timed stretch is empty before the next "all gone" stretch ends, nor an EMP hold, nor own-motion spawns in the density; one budget serves all difficulties; `@tool` code never instantiates an enemy scene; a moving action hangs on a stop without a hold, never on a time cue; waves fire in child order; offsets of formations are design units, routes are view pixels.

### 5.14 Skill challenges, and the end of the internals page

**Page** `skill_challenges` (existing row, linked to the internals page today). Rules with proof: audit/level.md, section 2.3.

**Owns:** when a window opens and that nothing announces it; what spoils it (hull damage, not a hit a shield takes; healing never does); what it pays, that the combo does not multiply it, what a clean one does to the combo; that the difficulty does not change it; the table of the two challenges with start, length and pay. `docs/game/systems/scoring.md` keeps one short paragraph and a link; its *Base points* table and heading are read by a test and stay. The undecided point about the first hit in a window moves to this page.

**The internals page** (`docs/assault-spawning-scoring-internals.md`, old lines 137-537; the first part was moved by the waves task):

| Part | Goes to |
|---|---|
| 3.1-3.5 and the table in 5 | `assault.md` → *Scoring*, as a short description of the scoring code (who connects what, order of a kill, an escape, a wave bonus). No copies of `score_tracker.gd` |
| 4.1-4.3 | *Implementation* of `skill_challenges` |
| 4.4 | its *Stats* |
| 3.6, 4.5, 7 | already in `scoring.md`: compare, drop |
| 6, the old wave-index bug | history, but three facts stay: `section_loaded` before any spawn; `add_child()` and the shard's announcement are both deferred, in this order; `_on_enemy_freed()` needs its `is_instance_valid` guard |

Then **delete the file** and repair what names it: `docs/README.md`, `PROJECT.md`, `assault.md`, `scoring.md`, `docs/standards/templates/system.md` (name `scoring.md` with the *Scoring* section of `assault.md` as the example), `docs/discrepancies.md`. The row about the start time is resolved. The three undecided rows that quote the page keep their question: reword them so they name the code and `scoring.md`.

**Correct** in *Scoring*: ten enemy configs cost nothing when they leave, not only the Bonus Drone (write no count); the multiplier snaps back when its time is up, it does not decay; a sixth signal, `boss_escort_spawned`, is connected; the level's director starts the challenges, not `LevelDirector`.
**Undecided, new row:** the window runs on while the game is paused (`skill_challenge_runner.gd`, `create_timer()`), so a pause as long as the window pays the clean bonus. Read from the code, not run: say so. Record the stale comments of `skill_challenge_resource.gd` as a row; do not change them.

### 5.15 Enemy routes

**Page** `enemy_routes` (existing row). Rules with proof: audit/level.md, section 2.2.

**Owns:** every mission ship except bosses and structures flies a drawn path with its own mind switched off; the path is fixed in the world; stops, speeds, facing; it attacks only at marked points, and only while in view; a refused attack is skipped; a dash ends the path; how it leaves; what an EMP does to it; it always plays as on Normal; allies, asteroids and the Bonus Drone. "Each family has its own actions": the roster's table stays the overview.

**Sources:** `assault_routes.md`, all of it (old `assault.md` 252-426). The bullets about single families under *Cues and route actions* (guns, dashes, ordnance, heavies, twin and Tender, Carrier; 9,000 characters) are compared with *Assault: route actions* of each `ENEMY.md`, then removed; the shared helpers (`RouteBurst`, `RouteDash`, `live_spawn`, `cue_tail`) stay. The roster's *Quick Rules* (889-905) keep their heading, because a rule file links to it: each row becomes one instruction with a link. The roster's *Assault route actions* lose the phase number. `PROJECT.md` bullet 129.
**Keep these traps:** three scripts must not name `RouteFollower` or `WaveManager` (`laser_tender.gd`, `carrier_hangars.gd`, `carrier.gd`), and `base_enemy.gd` finds the follower by its method, or a script cycle leaks at exit; every Bomber drop needs a `bay` cue 0.3-0.6 s before it; a Carrier's route outlasts the drones it launched (L15).

### 5.16 Difficulty

**Page** `difficulty` (existing row). Rules with proof: audit/level.md, section 2.4.

**Owns:** the four levels and where they are chosen; what they change (warnings, pauses, aim, decisions, teamwork, rockets, some tactics) and what never changes (health, damage, speed, size, reach, points); the table of factors, which stands in no document today: read it from `FACTORS`, `GLOBAL_FLOORS` in `enemy_difficulty.gd`; what a change reaches at once in the hub and after a restart in a mission; enemies without a difficulty. The hub's numbers are on `encounters`: link. Tactics that switch on per level are named as an idea, with a link to the enemy; no list of single values.

**Sources:** `global_enemy_ai.md` → *Enemy difficulty* (old 1400-1527): the seam, the maps and the applier stay; the bullets per family (small craft, specialists, heavies, late systems; 5,500 characters) are compared with each `ENEMY.md` and removed; the busy-time rule stays; test duties go to `tests/README.md` → *Difficulty in tests*. `assault_levels.md` → *Difficulty variants* (old 485-536): masks and seeds stay; Level 1's variants stay under *Level 1*; its test lists go to `tests/README.md`. The roster's paragraph **Difficulty** (69-76) becomes a link. No `PROJECT.md` bullet.

**Correct:** in a mission not only the layout depends on the level: the Space Fortress, the turret pair, the jamming tower and its linked turrets take the chosen level too, because they fly no route; its escorts do not. `global.md` → `ShipConfig` "base of all ten entity configs": write no count, and remove the discrepancy row. The Sniper's three listed settings change on Hard as well.
**Keep these traps:** a spawn for only some difficulties goes last in its wave, or the Normal seeds after it move; `SettingsState.DIFFICULTY_VALUES` is not a difficulty map; a shortened pause stays longer than the weapon's busy time, or the harder level fires less; tests write config through `privatise_config()`. Known gap: no number was play-tested.

### 5.17 Encounters

**Page** `encounters` (existing row). Rules with proof: audit/level.md, section 2.5. Open Space only.

**Owns:** patrols, random groups and the Salvage Drone; the table of patrols (who, where, sees, loses, returns) and the table of random groups (who, weight, threat); a group notices together; chase, search, leash, return home, and when a hit brings them back; ships that keep their own rules; when and where random groups come, the threat budget and the caps, all by difficulty; removal and respawn, never because of the screen; a broken group and its reinforcement; the Salvage Drone; nothing is saved.

**Sources:** `open_space.md` → *Where groups appear*, *The encounter director*, *Tests of the encounters*, *Cleanup and respawn*, *The Salvage Drone*, *Squad channel* (old 321-359): code stays, in plain order; the squad channel links to `squads`; the acceptance replay goes to `tests/README.md`. The roster's paragraphs **Random encounters** (63-68) and **Threat costs** (683): the costs become one table on this page, checked against `threat_cost` in the configs; `tests/README.md` points to it by name, so follow that pointer. `PROJECT.md` bullet 113.
**Undecided, new row:** a patrol that has not noticed you does not react to being shot from out of its sight (`anchor_idle.gd` `notify_damaged()` returns unless it is on its way home).
**Keep these traps:** never remove a hub enemy by camera, screen or distance; `hub_dynamic()` is append only, the roll walks its order; ships stay flat in `EnemyContainer`; the jitter of an anchored entry stays the full circle. No number was play-tested.

### 5.18 The hub's patrols and placed sites

`open_space.md` → *Patrols*, *Placed sites*, *Adding something to the hub* (old 249-320) becomes a readable map of the sector for somebody who wants to change it. Who patrols where is now a table on `encounters`: here stay the draw order and its reason, `patrol_seed`, the exports, the scene children (`HubDefenseSite`, `TacticalSpace`, `HeavyGround`, the jamming towers), and the recipe. Clearance numbers in running text go to `tests/README.md` → *The hub clearance check* when somebody needs them to place a thing, otherwise they are history. Every "is the last brain" sentence but the Dreadnought's is out of date: state the present order once.
**Correct:** `docs/game-structure.md` says every hub enemy belongs to an encounter; the site's turrets and the two jamming towers do not.
**Keep these traps:** new patrols are appended after the last draw; a `JammingStructure` goes under `EnemyContainer`, never `TacticalSpace`; an unknown hazard kind counts as radius 0 in the sweep; no headless test shows that the drones stay quiet while the player waits at a planet.

### 5.19 Race

**Page** `race` (existing row; status `Implemented — cannot be opened from the hub`, the same on page and row). Rules with proof: audit/level.md, section 2.6.

**Owns** the shared rules only: start, goal, flying forward and steering; top speed, how it falls, what pads and hits do to it; the brake; walls, rivals and pads that hurt; what destroys a ship at once; lasers and their safe gap; trapped pads; places; how the race ends; what it does not do (no score, no stars, no difficulty). Values that the race itself owns are in *Stats*; those of one racer stay in its `RACER.md`, those of a track piece in `assault/scenes/race/track/RACE_HAZARDS.md`.
**Sources:** `assault.md` → *Race sub-mode* (old 1298-1346): code stays; `RACE_HAZARDS.md`: rules leave, pieces stay, and the boost pad gets its own section, which it lacks.
**Correct:** being destroyed restarts the race after 2 s, not at once; the track moves at top speed times `cruise_factor` plus the leap of a pad; speed streaks exist (remove that discrepancy row). The other race rows belong to the racers' documents and stay.
**Undecided, new rows:** after "FINISH!" nothing leads back, and the race has no pause menu; losing the last hull in a race also opens the GAME OVER screen and pauses the game (from reading, not run); the mission text asks for a win, but any place finishes. Record the stale comment on `cruise_factor` in `race_participant.gd` as a row.
**Keep this trap:** a pad's `disabled_duration` is longer than its `retrigger_cooldown`. No test covers a race rule: say it on the page.

## 6. Entry points

After all pages exist:

- **`docs/architecture/PROJECT.md`** becomes a short map: game loop, module map with the new files, autoloads, shared systems, where element documents are, related pages, keeping it current. *Conventions* disappears; a line in its place points to the coding standards, the game reference and the module files. Any bullet still there is moved by the steps of section 2. The table of autoloads was partly written by the weapon-loadout epic: keep its text.
- **`CLAUDE.md`:** one row in *Where to look* for rules of play (`docs/game/systems/`, through the game reference); the row on shared components and the sentence on long files name the files and sizes that are true now. Limits: 200 lines, 12,000 characters.
- **`docs/README.md`:** rows for the new module files, one row for `docs/game/systems/`, none for deleted pages.
- **`docs/standards/documentation.md`:** the home table in section 1 (shared components: the four `global*.md`; "until it exists" goes away for combat and level rules); section 2 as built. `docs/standards/gdscript.md`: its links lead to the new places.
- **`.claude/rules/`** (`enemies`, `projectiles_hazards`, `levels`, `open_space`): each names the system pages of its area in one line. At most 40 lines and 4,000 characters; no values.
- **The documentation skill:** which file describes which folder; step 5 "shared parts have no page of their own" names the four files and the system pages.
- **`docs/game-reference.md`:** no row of the 16 systems leads into `docs/architecture/`. **`docs/game-structure.md`:** links.
- **Sweeps:** `grep -rn "Phase [0-9]\|Ph[0-9]\|(t[0-9]" ` over the module files: what is left is either in a part this epic does not own (*Player ship*, *Autoloads*, menus, modules, pickups) or is removed. `pointers.py all`: every pointer from a living document that is left becomes a link where that is easy. `check_move.py`, `check_migration.py coverage`: ok.

## 7. The closing lookup and the report

**The lookup.** Phase 2 found only 9 of 20 facts at the first try, and its reader had seen the old text. So here:

1. Agent A reads only the **old** text (`git show 01e09660:<path>`, the areas in `check_move.py`) and writes at least 40 questions with answers: two or more for each of the 16 pages, and some for the pool, rounds and rockets, level tools and the hub. A third as a player would ask, a third as a developer, a third about traps.
2. Agent B is a fresh subagent (`general-purpose`, not a fork). It gets the questions without answers and must not use `git`, search or the code graph, nor open `docs/plans/`. It starts at `CLAUDE.md` and for each question names page and heading **before** it opens them; at most three pages per question. It notes the way and the answer.
3. Score each question: found, partly, missed, wrong answer. For each that is not found: is the fact missing (restore it), or in the wrong place (move it, or rename the heading)? Repair.
4. A second round with at least 20 **new** questions and a **new** reader. Repaired facts asked again prove only the repair. If fewer than 8 in 10 are found, repair and do one more round with new questions; then report the numbers as they are.

**A second reader for truth.** One subagent takes three rules from each of the 16 pages, proves or disproves them in the code and reports `file:line`. Correct what is wrong and look for its neighbours.

**Closing.** `check_move.py all` prints `moves: ok (22 records)`; `check_migration.py coverage` ok; `pointers.py` clean; the gate green. Then the dossier `docs/epics-done/cmy7e55mf00izo32xr8unk4rf/` (`PRD.md`, `SOURCES.md`, `REPORT.md`) and `## Phase 3 - as built` in `docs/ideas/cmy68ho4g00wxqs2ygi46oxq3/DECISIONS.md`. The report has: sizes of all documents before and after, rows per fate, both lookups with their misses, corrections, open questions for the owner with the Mining Laser first, and a list for the next phase: which `ENEMY.md`, `HAZARD.md` and `RACER.md` files repeat a system page and what they should link to.

## 8. Risks

| Risk | Guard |
|---|---|
| A fact is lost | `check_move.py`: every vanished sentence needs a row; the row limit makes lazy rows impossible |
| A reworded rule means something else | proof in the code for each rule; the second reader in section 7. No automatic check can see this |
| A fact is kept but not found | plain headings, *On this page*, borders between pages, the lookup |
| The split breaks links silently | the gate finds links with a heading; `pointers.py` finds the others; whole-page links are searched by file name |
| Tasks run at the same time and edit one file | the board has run the tasks of an epic one after another on one branch so far. After the split most tasks touch different files; `PROJECT.md` and the index are shared, but each task edits its own lines |
| The loadout epic edits `assault.md` or `global.md` meanwhile | its sections stay where they are, with their headings |
| A task is larger than its size suggests | areas are 11,000-35,000 characters of old text. A run that cannot finish keeps its record and notes, and the next one continues |
| The gate's time | the new check reads one folder and one table |

## 9. Out of scope

- Repairing the Mining Laser and every other place where the game may be wrong: rows for the owner.
- Player and game-wide systems (overheat, dash, flight and boost, aiming and camera, weapon modes, loadout, ship modules, saves, pickups, mission select, dialog, menus and HUD, Infiltration).
- Converting `ENEMY.md`, `HAZARD.md`, `STRUCTURE.md` and `RACER.md` files, and replacing their repeated rules by links; the mission page of Edelia; templates for further kinds.
- The roster's heading *First-pass roster (IDEAS §36)*, which a test reads; splitting `tests/README.md`; stale code comments no row in scope names.
