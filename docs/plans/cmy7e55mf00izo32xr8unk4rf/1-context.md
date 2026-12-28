# Context: combat and level systems

What exists today, measured on commit `10da6584`. Two audits hold the detail, and the plan and the agents who move text work from them:

- [audit/combat.md](audit/combat.md): health, projectiles, warnings, hazards, cover, jamming, parts, bosses, squads, enemy behaviour.
- [audit/level.md](audit/level.md): waves and layouts, routes, skill challenges, difficulty, encounters, race, scoring internals.

Each has a map of every section with its destination, the rules of play with the code that proves them, contradictions, duplicates and traps.
Apart from one check in the engine ([2-research.md](2-research.md), section 3) all rules come from reading the code.

## Modules and files involved

| Path | Characters | What it holds | Why it matters here |
|---|---:|---|---|
| `docs/architecture/modules/assault.md` | 172,450 | 28 headings; 324 history marks, 14 headings name a phase | about 84,000 describe levels, routes and race, 83,000 combat; much of it repeats `ENEMY.md` files |
| `docs/architecture/modules/global.md` | 196,005 | 46 headings; 269 history marks, 9 headings name a phase | combat, enemy AI, hazards and difficulty are about 138,000; the rest (autoloads, menus, pickups) is out of scope |
| `docs/architecture/modules/open_space.md` | 93,899 | section 3.3 is 36,900 under one heading that lists ships | encounters are mixed with places, test clearances and phases |
| `docs/architecture/PROJECT.md` | 59,810 | *Conventions*: 25 bullets, 48,700 characters | the bullets are in scope whole, with *Per-entity behaviour docs* (3,900) |
| `docs/BULLET_POOL.md` | 20,352 | pool, copied code, one fact told three times | five statements are wrong |
| `docs/assault-spawning-scoring-internals.md` | 22,381 | spawning, scoring, challenges, history of one bug | repeats `scoring.md` and `assault.md`; four open owner questions quote it |
| `docs/enemy-roster.md` | 77,201 | roster table, spawn recipes, weapon tables, four rules of play | the best player-side text about heavy ships and cover stands here |
| `docs/game/systems/scoring.md` | 17,156 | the only finished system page | the pattern for all new pages |
| `docs/game-reference.md` | - | *Gameplay systems*: 27 rows, 13 in scope | rows change their link; three rows are new |
| `.claude/rules/*.md` | at most 4,000 each | `levels`, `open_space`, `projectiles_hazards`, `enemies` link to headings that will change | limits: 40 lines, 4,000 characters |
| `docs/standards/documentation.md`, `templates/system.md`, `gdscript.md` | - | homes, template, links into `global.md` | the template names the internals file as its example; it needs another one |
| `.claude/skills/game-documentation/SKILL.md` | - | which page to update for which folder | must know the new files |
| `tests/integration/test_docs_integrity.gd` | 781 lines | 26 tests, 1.03 s alone | gets the new check |

## Existing code and tools to reuse

| Path | What it gives us |
|---|---|
| `docs/standards/templates/system.md` | the order of a system page: rules of play, states, interactions, stats, implementation |
| `docs/game/systems/scoring.md` | how undecided points and links to internals look in practice |
| `test_docs_integrity.gd` `_tables()`, `_links()`, `_slugs()`, `_reference_messages()` | everything the new check needs. Each check is a function that returns messages, with a made-up case that proves it can fail. It already compares a row's status with the page's `**Status:**` line, but only when the row's link has no `#` |
| `test_docs_integrity.gd` `_points_messages()` | the pattern for comparing a table with the code |
| `docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py` | `coverage` prints `coverage: ok` today; it fails when a place named by a phase 2 record disappears. About 150 rows name places in the files of this phase |
| [vanished.py](vanished.py) (new) | lists the sentences of an old page that are in no living document any more. See research, option C |
| [pointers.py](pointers.py) (new) | lists pointers of the form *page → heading* that are not links. The gate does not check them |
| `tools/codegraph/q explain`, `callers` | proof for each rule while a page is written |

## Where the 25 bullets of PROJECT.md go

A bullet's fact is nearly always told somewhere else already: of about 600 names in backticks, 69 are written in no other living document, and most of
those are longer spellings of names that are (a full path, a call with its arguments). So the work is to compare, merge and delete, not to move blindly.

| Line | Bullet | Rules of play go to | Code and one-element facts go to |
|---|---|---|---|
| 89 | levels are checked by rules | - | layout lint (already there) |
| 95 | level 1 is a layout | - | the *Level 1* section |
| 99 | editor clock | - | the timeline dock (already there) |
| 104 | contact profile | `health_and_armour` | *ContactProfile* |
| 113 | encounters, not the camera | `encounters` | `open_space.md` 3.3 |
| 114 | message channel | `squads` | *SquadComms*, *IdleProfile* |
| 115 | roles through a board | `squads`, `enemy_behaviour` | *SquadController*, *AnchorIdle* |
| 129 | route ship acts through cues | `enemy_routes` | routes |
| 135 | armour as deflection | `health_and_armour` | *Armour* |
| 141 | break contact, line of sight | `enemy_behaviour`, `wrecks_and_cover` | *Enemy AI* |
| 146 | ordnance outlives its owner | `projectiles` | `BULLET_POOL.md` |
| 151 | rockets: impact and blast | `projectiles` | enemy rockets |
| 161 | enemy shields | `health_and_armour` | *Enemy shields* |
| 169 | destructible parts (4,700) | `destructible_parts`, `boss_phases` | *Destructible parts*; Heavy Gunship and Carrier `ENEMY.md` |
| 196 | picks a round | - | enemy rounds, `BULLET_POOL.md` |
| 204 | burst size, forward is the nose | - | *BurstClock*, *Facing* |
| 210 | formation is a layout | `waves_and_layouts`, `squads` | *SquadController* |
| 214 | leaves on a budget | `enemy_behaviour` | *EngagementBudget* |
| 222 | `max_turn_rate` | - | *Enemy AI* |
| 228 | state light | `attack_warnings` | *StateLight* |
| 236 | hazards | `hazards` | *Hazards* |
| 253 | heavy ships and the battlefield | `wrecks_and_cover`, `hazards` | *Hazards*, *Enemy AI* |
| 263 | mines (4,900) | `projectiles`, `jamming_and_emp` (disruption) | `MINES.md`, `mine_layer/ENEMY.md`, `minefield/HAZARD.md` |
| 304 | energy weapons (11,700) | `projectiles` (friendly fire), `attack_warnings` | `BEAMS.md`, `defense_turret`, `shield_generator`, `twin_laser_drone`, `laser_tender` `ENEMY.md`; `turret_group`, `laser_fence` `STRUCTURE.md` |
| 361 | electronic warfare (7,800) | `jamming_and_emp` | *EMP*, *Ability lock*, *Seeking ordnance*; `hacker_frigate`, `jamming_structure` `ENEMY.md`; `emp_zone/HAZARD.md` |

*Per-entity behaviour docs* becomes links: the bosses' facts are in their `ENEMY.md`. The remark that the container is polled, so a wreck holds its
section open, belongs to `waves_and_layouts` and the level director's code text.

## Conventions that constrain this

- **Homes** (decision log, phase 1): rules of play in `docs/game/systems/`, components in the `global` module page, tests in `tests/README.md`,
  history in dossiers. No redirect stubs. `docs/architecture` does not move.
- **Page shape:** design has no class, file or node names. Numbers stand only under *Stats*, each with its setting, and only where the value is
  owned. A value of one enemy stays in its `ENEMY.md`. Headings in sentence case without phase numbers.
- **Undecided points** are a line `> **Undecided:** `. The game may be wrong: a row under *Undecided* in `docs/discrepancies.md`.
- **A fact goes under the heading that somebody doing that work would open** (phase 2, as built).
- **Pinned by tests:** in `enemy-roster.md` the headings *Roster at a glance* and *First-pass roster (IDEAS §36)* and their rows
  (`test_enemy_docs.gd`); the headings of each `ENEMY.md`; *Base points* of `scoring.md`.
- Only comments may change in `.gd` files. No scene, resource, art or behaviour changes.

## Dependencies and blast radius

**Links with a heading** break the gate when a heading changes. That is the wanted alarm:

| Page | Links to a heading | Whole-page links | From |
|---|---:|---:|---|
| `assault.md` | 23 in 7 files | 47 in 25 files | game reference, `rules/levels.md`, `rules/projectiles_hazards.md`, `tests/README.md`, big asteroid |
| `global.md` | 35 in 6 files (27 of them in the game reference) | 91 in 18 files | game reference, `gdscript.md`, `tests/README.md`, rules |
| `open_space.md` | 23 in 2 files | 19 in 11 files | game reference, `rules/open_space.md` (the 3.3 anchor, 200 characters long, four times) |
| `PROJECT.md` | 1 | 12 in 11 files | game reference (*Ability jamming and EMP*) |
| internals | 1 | 10 in 6 files | game reference (*Skill challenges*) |
| `enemy-roster.md` | 5 in 5 files | 15 in 9 files | game reference, skill, standards |
| `BULLET_POOL.md` | 0 | 10 in 5 files | coding standards and others |

Records under `docs/plans` and `docs/epics-done` have no Markdown links to any of these pages except five to the roster, and the check skips them.

**Pointers without a link do not break the gate.** `pointers.py` finds 99 of them today (such as `assault.md → *Cues and route actions*`, 15 times in
`ENEMY.md` files); four lines it reports today are false alarms. Two are in code: `level_1_budget.tres` and `enemy_difficulty.gd`. Whole-page links
also stay green when the text moved to another file: 47 + 91 of them have to be looked at.

**Phase 2's records:** a renamed or moved heading makes `check_migration.py coverage` report the row. It is not in the gate.

**The running weapon-loadout epic** (`cmukamteg00e9p52xi2fuoxrx`): t1-t3 are done, t4 and t5 (ship menu) are open. They touch *Player ship* in
`assault.md` and *Autoloads* and *Ship menu* in `global.md`, which this phase leaves alone. If the parts of `global.md` that stay keep their headings, the two epics do not
collide.

## Risks, edge cases, testing requirements

| Risk | Why it is real | Guard |
|---|---|---|
| A fact is lost in rewording | about 4,100 sentences stand in the seven pages, and rules get rewritten in other words | `vanished.py` per page; every sentence it prints gets a fate in the record |
| A fact is kept but not found | 9 of 20 at first try in phase 2 | plain titles, a contents list, lookup by a fresh reader at the end |
| "Drop, it is already in the ENEMY.md" is wrong | neither audit compared the element paragraphs line by line | whoever drops a paragraph compares it first and merges what is missing |
| A wrong sentence is carried over | the audits found about 23 new contradictions, some in text that looks authoritative | each rule on a new page needs its code proof; the audits list it |
| A pointer goes stale in silence | 99 pointers, 138 whole-page links | `pointers.py` at the end of every moving task, and turn pointers into links where the line is touched |
| Two tasks edit the same big file | almost every task touches `assault.md` or `global.md` | tasks in one chain; each removes from the module page what its system page takes over |
| The gate's time | 222 of 240 s; the documentation test is 1.03 s | the new check reads one folder and one table: milliseconds |
| A test pins a heading | `test_enemy_docs.gd` and the roster | leave these headings, or change test and page together |

**Tests this phase needs**
- Every file in `docs/game/systems/` has exactly one row under *Gameplay systems* that links to it without `#`. Made-up cases: a page without a row, a row
  that names a page with an anchor, two rows for one page.
- Everything else is checked by hand or by the scripts here. No gate step can tell whether a rule is true.

## Open questions for the plan

They are listed with a recommendation in [2-research.md](2-research.md), section 6.
