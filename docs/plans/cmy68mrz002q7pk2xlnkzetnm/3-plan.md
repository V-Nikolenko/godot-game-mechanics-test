# Documentation foundation: audit, target structure, writing standards, game reference index and docs skill

## Summary for the owner

**What will be different.** The game itself does not change. The project gets one page that lists everything in the game (every enemy, boss, hazard, weapon, pickup, upgrade, mission and system), each with one sentence, a status and a link to its best description. Where no description exists, the page says so, and that becomes the work list for the next phase.

**What gets built.** The page above; a short set of writing rules with a template for each kind of element; a list of places where documents and the game disagree; one documentation skill that replaces the current one; and an automatic check for broken links and missing entries. Two existing documents are rewritten to prove the templates: the big asteroid and the scoring rules.

**Left out, for later phases.** Writing the missing documents, shrinking the main instruction file, and the coding standards. The project runs on Godot 4.6, so those standards should be written for 4.6, not 4.5.

**Main risks.** The check proves that entries and links exist, not that a sentence is true. From now on, a broken link or a new weapon without an entry stops a task from being delivered, also in other work.

**Choices for you** (the default is what gets built unless you say otherwise):
1. Should descriptions of enemies, hazards, racers and the player's ships stay next to their scenes, with only the rest under `docs`? *Default: yes. Moving them breaks an existing check and dozens of links for no gain, and the new page hides the difference.*
2. May the new skill replace the old one? *Default: yes, so two never compete. One line in the running weapon-loadout plan is updated to the new name.*
3. Is Infiltration "Experimental", the race "Implemented, but cannot be opened from the hub", and the Voeter K05M assault mission, which has a menu entry but no level, only "Proposed"? *Default: yes to all three.*
4. The audit found six spots where the game itself may be wrong (for example, Final Resort's menu text promises your health back, but the game never gives it back), and racers with 10 shield charges where their documents say 1 or 2. Should these be fixed? *Default: only recorded, as undecided. You decide which become tasks.*

## For every task

**Goal of the epic.** Rules, templates, one index, one discrepancy list, one skill, one automatic check. **No game behaviour changes**: no `.tscn`, `.tres` or game `.gd` file is edited. The only code is `tests/integration/test_docs_integrity.gd`. Order: t1 to t9.

**Where a document lives (one rule).** If an element has its own scene folder, its document is in that folder: `ENEMY.md` (bosses too), `HAZARD.md`, `STRUCTURE.md`, `RACER.md`, `ALLY.md`, `PLAYER.md`. Otherwise it is `docs/game/<category>/<id>.md`, with `<category>` one of `weapons`, `upgrades`, `pickups`, `interactables`, `missions`, `systems`, and `<id>` the id the code uses (`sniper_shot`). A folder appears with its first document. Never leave a redirect stub.

**Pages that do not exist yet.** Documents name each other with real links, and the check fails on a dead one. So a page that a later task creates is named in backticks (`docs/game-reference.md`), and the task that creates it searches the living documents for that name and turns each mention into a link. This applies to `docs/discrepancies.md` (t3) and `docs/game-reference.md` (t4).

**New files**

| Path | Task | What it is |
|---|---|---|
| `docs/README.md` | t1 | map of `docs/`: what is current, what is a record |
| `docs/standards/documentation.md` | t1 | the writing rules |
| `docs/standards/templates/{enemy,boss,structure_hazard,weapon,pickup,upgrade,system}.md` | t1 | seven templates |
| `tests/integration/test_docs_integrity.gd` | t2, extended by t4, t5, t8 | the automatic check |
| `docs/discrepancies.md` | t3 | documents against code |
| `docs/game-reference.md` | t4, t5 | the index of all game content |
| `.claude/skills/game-documentation/SKILL.md` | t6 | replaces `updating-project-docs` |
| `docs/game/systems/scoring.md` | t8 | moved from `docs/scoring_guide.md` |

**Status labels, exactly these four**, spelled like this:
- `Implemented`: it runs in the game's code.
- `Experimental`: it runs, but the owner treats it as a trial or prototype.
- `Designed, not implemented`: an approved plan exists; the code does not, or only partly.
- `Proposed`: only an idea.

A note may follow after ` — `: `Implemented — placed nowhere`. "Not play-tested" is not a status; it goes under known gaps.

**Markers**
- Undecided question, anywhere in a document: a line starting `> **Undecided:** `. A statement without a marker means "true in the code today".
- Proposals stand only in a last section `## Proposals`, never among facts.
- An index row with no document says exactly `not documented yet`.

**Truth**
- The code wins. Read the code before writing a statement; existing documents are not a safe source for racers, scoring, pooling and ship modules. Use `tools/codegraph/q explain <Class>`.
- Never invent a mechanic, a value or a reason. Unknown means `> **Undecided:** …`.
- A document that disagrees with the code gets a row in `docs/discrepancies.md`, not a silent fix. Only t2, t7, t8 and t9 fix documents, and only the ones they name. Turning the name of a new page into a link is not a fix and is always allowed.
- No text is deleted without a new home named in the task's report.

**Must stay as it is**
- `test_enemy_docs.gd` and every `ENEMY.md`. That gate needs the headings `## Design checklist (IDEAS §43)`, `## Variants`, and lines starting `**Combat verb:**` and `**Known gaps:**`.
- Paths of `docs/plans`, `docs/epics-done`, `docs/ideas` (the board uses them) and `docs/architecture` (a hook uses it). Records are history: do not edit them, except where a task says so.
- `CLAUDE.md` is edited only by t6 (skill name) and t9 (pointers).

**Living documents** means every `.md` in the project except those under `addons/`, `graphify-out/`, dot-folders, `docs/plans/`, `docs/epics-done/`, `docs/ideas/` and `docs/superpowers/`.

**Another epic is running** (weapon loadout). It edits `assault.md`, `global.md`, `PROJECT.md` and `CLAUDE.md` and adds `LoadoutState`. Read weapons and the ship menu from the code on the day you write.

**Tests.** GUT; read the house rules in `tests/README.md`. The check must print nothing when green and take well under a second. Run it alone with `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/integration/test_docs_integrity.gd -gexit`; finish with `bash /agent/verify.sh`.

**Style.** Short, plain sentences. No phase numbers, task keys or history in the new documents. Until t6, CLAUDE.md names the old documentation skill; for this epic follow this plan instead.

## 1. Problem

The project has about 1.9 MB of living documentation in 75 files, and no page that says what the game contains. The audit is in `1-context.md` in this directory. In short:

- Enemies, hazards, structures and racers have documents beside their scenes. The five main weapons, the ally fighter and one race obstacle have none. Pickups, modules and most systems are sections of files of up to 191 KB.
- Documents without a check drift: all six racer documents have wrong numbers. Most errors are a number copied into prose.
- The current documentation skill tells writers to use a deleted class and to copy a document with wrong numbers. It cannot find gaps or check links.
- Nothing separates what is built from what is only planned.

## 2. Design

### 2.1 Structure and shared concepts

New layout; everything not listed stays where it is.

```
docs/
├── README.md               map: what is current, what is a record
├── game-reference.md       the index of game content
├── discrepancies.md        documents against code
├── standards/
│   ├── documentation.md    the writing rules
│   └── templates/          one per category
├── game/                   elements without a scene folder
│   └── systems/scoring.md  the first one
├── architecture/           how the code is built (unchanged)
└── plans/ epics-done/ ideas/ superpowers/ enemy-rework/ race-improvements/   records
```

**Each fact has one home; everything else links to it.**

| Kind of fact | Home |
|---|---|
| One element's behaviour and values | that element's document |
| Rules of play shared by several elements | `docs/game/systems/<id>.md`; until it exists, the section the index links to |
| How a shared component works and how to use it | `docs/architecture/modules/global.md` |
| Project-wide code conventions | `docs/architecture/PROJECT.md` → *Conventions* |
| How to write a test | `tests/README.md` |
| Why something was built that way | the epic's dossier in `docs/epics-done/` |

**Rejected.** Everything under `docs/`: it breaks `test_enemy_docs.gd`, about 15 scripts and 38 living documents that name `ENEMY.md`, and separates a document from the scene it describes. Everything beside the code: weapons and systems have no folder of their own. Documents under `docs/` with stubs beside the scenes: two files per element, one always stale.

`docs/README.md` (t1) is at most 60 lines: one table of current pages (path, what it answers), one table of records with the note "history; may not match the game". Records are `plans`, `epics-done`, `ideas`, `superpowers`, `enemy-rework/current-enemies.md`, `race-improvements` (all built, one optional tolerance change was not), `sniper-enemy.md`, `discovered-bugs.md` (a closed log), `ProjectStructure.md` and `assault/DEVELOPMENT_PLAN.md`. Each task that adds a page adds its own row, so no row links to a missing file. When t1 runs, `docs/game-reference.md` and `docs/discrepancies.md` do not exist: name them in backticks if the text needs them.

### 2.2 The writing rules

`docs/standards/documentation.md`, at most 200 lines, rules only, no history. Sections and what each must settle:

1. **Before you write**: read the code first; one page, one purpose; find the fact's home (repeat the table of homes) before adding text.
2. **Where it goes and what it is called**: the location rule and the table below, so that every kind of element in the index has a place. File names under `docs/game/` are the code id in `snake_case`. A variant without its own file is a paragraph under `## Variants` of its base's document.
3. **Shape of an element document** (order is fixed):
   - `# <Name> — <role>`
   - `**Status:** <label>[ — note]`
   - two sentences that stand alone: what it is, and what the player has to do about it
   - `**Concepts:**` links to shared pages, when there are any
   - `## Design`: what the player meets. No class names, file names or node names.
   - `## Stats`: the only place with numbers. Table `Property | Value | Setting`, where *Setting* is the exported name or resource field the value comes from.
   - `## Implementation`: scenes, scripts, settings, signals, how it is spawned, tests, files. Says how, never why it is fun.
   - `## Proposals`, only when there are any.

   A section that does not apply is left out, not filled with "none".
4. **Behaviour**: present tense; trigger, then what happens, then how it ends; say what the player sees before it hurts; name the mode when Assault and Open Space differ. Prose names a value ("the dash telegraph"), it does not repeat the number.
5. **Interactions**: a table `With | What happens | Where it is defined`, linking to the other side. The rule is written once, on the side that owns it.
6. **Links**: relative Markdown links for documents, never a bare path in backticks; code paths in backticks. The one exception is a document that does not exist yet: name it in backticks, and whoever creates it turns the name into a link. Link to a heading only when the target is one part of a long page. Renaming a heading means fixing its links (the check fails otherwise).
7. **Status, undecided, proposals, discrepancies**: the four labels with the test for each, the `> **Undecided:** ` marker, `## Proposals`, and when to add a row to `docs/discrepancies.md`. State the rule for contradictions: record both sides, do not choose silently.
8. **Numbers**: write a value once. A comparison table is allowed only when the comparison is the subject of the page, and it names the setting.
9. **Formatting**: one `#` per file; sentence-case headings, no phase numbers or task keys in headings; tables for data, prose for behaviour; fenced code with a language; lines of about 120 characters.
10. **The index**: when to add, change or remove a row in `docs/game-reference.md`, its four columns (Name with the code id, What it is, Status, Document) and what each may hold, as defined in section 2.4 of this plan.
11. **Which template**: a table of categories. Racers, race track pieces, missions, interactables, allies, enemy weapon families and player characters have no template yet: use the shape in point 3.

**Homes for point 2**, to copy into the rules page. "Later" means the page does not exist yet and a later phase writes it; name such pages in backticks.

| Element | Home |
|---|---|
| Enemy, stationary enemy, boss | `ENEMY.md` in its scene folder |
| Hazard / structure / racer | `HAZARD.md` / `STRUCTURE.md` / `RACER.md` in its scene folder |
| Ally | `ALLY.md` in its scene folder (later) |
| Player character | `PLAYER.md` in its scene folder: `assault/scenes/player/`, `open_space/scenes/entities/player/`, `infiltration/scenes/entities/player/` (later) |
| Race track pieces | one shared page, `assault/scenes/race/track/RACE_HAZARDS.md` |
| Enemy weapon family | one page per family in its folder under `assault/scenes/projectiles/`, named after the family: `BEAMS.md`, `MINES.md`; later `ROUNDS.md`, `ROCKETS.md` |
| Main weapon, sub-weapon | `docs/game/weapons/<id>.md` (later). Their projectile folders get no page |
| Ship module, permanent upgrade | `docs/game/upgrades/<id>.md` (later); until then modules stay in `global/ship_modules/SHIP_MODULES.md` |
| Pickup | `docs/game/pickups/<id>.md` (later) |
| Interactable | `docs/game/interactables/<id>.md` (later) |
| Lore log | no page of its own: a row on the page of the interactable that shows it, `info_log_interactable.md` (later) |
| Destination and its missions | one page per destination, `docs/game/missions/<id>.md` with `<id>` = `edelia`, `voeter_k05m` or `fortuna_station`; each mission is a `##` section there (later) |
| Gameplay system | `docs/game/systems/<id>.md` |

A kind of element that is not in the table: choose by the location rule and add a row to the table in the same change.

### 2.3 The templates

Seven files in `docs/standards/templates/`. Each starts with two or three lines (when to use it, which existing document is a good example) and then holds the template inside **one four-backtick `markdown` fence**, so its placeholder links are not read as real links. Placeholders are `<angle brackets>`. Every template follows the fixed order *Design, Stats, Implementation, Proposals*; the table lists what each adds.

| File | Under `## Design` | Under `## Implementation` | Take from |
|---|---|---|---|
| `enemy.md` | behaviour, telegraphs, counterplay, difference per mode, difficulty | brain and phases, weapons, route actions, encounter use, spawning, files, tests | `fighter`, `defense_turret` `ENEMY.md` |
| `boss.md` | parts and what losing each does, phase ladder, escorts, death | part nodes, phase driver, bays, placement | `space_fortress`, `dreadnought`, `carrier` `ENEMY.md` |
| `structure_hazard.md` | who it affects, field or contact rule, telegraph, how it ends, how it is destroyed | nodes, who frees it, how AI avoids it, placement, files, tests | the 11 `HAZARD.md`, 2 `STRUCTURE.md` |
| `weapon.md` | firing pattern, heat, what stops the shot, strengths and weaknesses, how it is unlocked | mode resource, behaviour script, projectile, HUD icon, tests | `assault/scenes/player/weapons/` |
| `pickup.md` | effect, one-time or respawning, where found, message | script, save store, physics layer, placement | pickups table in `global.md` |
| `upgrade.md` | slot, passive or active, effect, cost or cooldown, difference per mode, how it is unlocked | module script, id and slot, save store, tests | `SHIP_MODULES.md` |
| `system.md` | rules of play, states, interactions, what is saved | owner scripts, signals, data, who uses it, tests | `scoring_guide.md`, its internals page |

- `enemy.md` must contain, between `## Design` and `## Stats`, the exact section the enemy gate checks: `## Design checklist (IDEAS §43)`, then `**Combat verb:** <question>?`, the 17-row table with the questions copied from an existing `ENEMY.md`, and a `**Known gaps:**` line. It also shows an optional `## Variants`.
- The "good example" lines are outside the fence, so they are real links and must work. `system.md` names `docs/scoring_guide.md`; t8 changes that link when it moves the page.
- `boss.md` does not repeat `enemy.md`: it says "start from the enemy template" and lists only the added parts.
- `structure_hazard.md` covers both; its first lines say which file name each uses.

### 2.4 The game reference

`docs/game-reference.md`: an introduction of at most 15 lines (what the page is, the four status labels, how to read the document column, a pointer to `game-structure.md` for how the game fits together and to `architecture/PROJECT.md` for how the code is built), then one table per category. About 145 rows (62 in part A, 81 in part B) and at most 40 KB; most of the size is link paths.

```markdown
## Hazards

| Name | What it is | Status | Document |
|---|---|---|---|
| Big Asteroid (`big_asteroid`) | A slow boulder that breaks into smaller asteroids when it is destroyed. | Implemented | [HAZARD.md](../assault/scenes/hazards/big_asteroid/HAZARD.md) |
| <a thing with no document> (`some_id`) | … | Implemented — placed nowhere | not documented yet |
```

- **Name** holds the display name and the code id in backticks. In the sections checked against the code, the first word in backticks must be the id. In the other sections the id is optional.
- **What it is**: one sentence, for a reader who has not seen the game, without numbers.
- **Document**: one link to the best current text. It may go to a heading (`…#mines-and-the-mine-layer`). The next phase's work list is: rows that say `not documented yet`, plus rows whose link goes into `docs/architecture/` or `SHIP_MODULES.md`, because those elements have no page of their own yet. Variants and race track pieces share a page for good and are not on that list.
- Never copy verbs, sizes or ranges from `docs/enemy-roster.md`; the enemy sections link once to its *Roster at a glance*.
- A pipe inside a cell is written `\|`.
- **When the page is created** (t4), search the living documents for `docs/game-reference.md` in backticks, above all `docs/standards/documentation.md`, and turn each mention into a link.

### 2.5 Index part A: things you meet

Sections in this order, with these exact headings:

| Heading | Rows | Document |
|---|---|---|
| `## Enemy ships` | mobile enemies under `assault/scenes/enemies/`, Carrier included | `ENEMY.md`; `hacker_disruptor` → `hacker_frigate/ENEMY.md#variants` |
| `## Stationary enemies` | `defense_turret`, `heavy_emplacement`, `power_source`, `shield_generator`, `laser_emitter`, `jamming_structure`, `sector_jammer`, `pulsed_jammer` | `ENEMY.md`; the last two → `jamming_structure/ENEMY.md#variants` |
| `## Bosses` | `space_fortress`, `dreadnought` | `ENEMY.md` |
| `## Hazards` | the 11 folders under `assault/scenes/hazards/` | `HAZARD.md` |
| `## Structures` | `turret_group`, `laser_fence` | `STRUCTURE.md` |
| `## Enemy weapons` | rounds, beams, pulse ring, rockets, bombs and torpedo, mines, hijack pulse | `BEAMS.md`, `MINES.md`, else a section of `assault.md` |
| `## Allies` | `ally_fighter` | `not documented yet`, unless a section really describes it |
| `## Racers` | the 6 folders under `assault/scenes/race/racers/` | `RACER.md` |
| `## Race track pieces` | the 7 scenes in `assault/scenes/race/track/` | `RACE_HAZARDS.md` or its section; `obstacle` is not documented |

Known statuses: `hacker_disruptor` and `obstacle` are `Implemented — placed nowhere`; racers and track pieces are `Implemented — the race cannot be opened from the hub`; everything else here is `Implemented`. Check each placement claim with `tools/codegraph/q explain` or a search for the scene's path before writing it. The four enemy-weapon families without their own file link to the nearest section; if only a passing mention exists, write `not documented yet`.

### 2.6 Index part B: the player's things and the systems

Sections in this order, after part A, with these exact headings:

| Heading | Rows from | Document |
|---|---|---|
| `## Player characters` | the Assault ship, the Open Space ship, the Infiltration character | sections of the module documents |
| `## Main weapons` | `UpgradeState.ALL_IDS`; names from `assault/scenes/player/weapons/modes/<id>.tres` | `not documented yet` for all five |
| `## Sub-weapons` | `SubWeaponResource.ALL_IDS`; names from `assault/scenes/player/weapons/sub_weapons/<id>.tres` | section of `assault.md` |
| `## Ship modules` | the 15 ids of `ShipModuleState.SLOT_MODULES`, with the slot in the sentence | its section of `SHIP_MODULES.md` |
| `## Permanent upgrades` | shield slots, boost charges (`ShipProgressionState`) | section |
| `## Pickups` | the 12 scenes in `global/pickups/scenes/`; id = file name without `.tscn` | the pickups section of `global.md` |
| `## Interactables` | `info_log_interactable` | section of `global.md` |
| `## Lore logs` | the 3 entries in `global/resources/logs/entries/` | section of `global.md` |
| `## Destinations and missions` | Edelia, Voeter K05M, Fortuna Space Station; the 8 mission resources in `open_space/scenes/mission_data/` | sections of `open_space.md` |
| `## Gameplay systems` | the list below | sections, or a page of their own |

Systems, about 27 rows: health, armour and shields; overheat; dash; Open Space flight and boost; aiming and camera; weapon modes and unlocks; weapon loadout; ship modules; progression and saves; pickups; scoring and combo; skill challenges; waves and level layouts; enemy routes; difficulty; encounters; squads and messages; boss phases and reinforcements; destructible parts; hazards; wrecks and cover; ability jamming and EMP; mission select and unlocking; race; dialog and cutscenes; menus, HUD and settings; Infiltration movement. Join or drop a row when the code shows it is not a system of its own, and say so in the report.

Known statuses, each to be checked in the code first:
- Infiltration character and movement: `Experimental`.
- Race system: `Implemented — cannot be opened from the hub` (the mission's `scene_path` is an absolute path on one computer).
- Weapon loadout: `Designed, not implemented — partly built` while the autoload `LoadoutState` or its menu is missing; otherwise `Implemented`.
- Destinations and missions: exactly the labels in the next table.
- The new weapons a later loadout epic may add are not listed: they have no names in an approved design.

| Destination or mission (`mission_number`) | Status cell | Why |
|---|---|---|
| Edelia; Fortuna Space Station | `Implemented` | their mission lists open in the hub |
| Voeter K05M | `Implemented — all its missions are locked` | the first one requires mission 2 |
| Edelia's Orbit (1) | `Implemented` | the one finished level |
| Edelia (2) | `Experimental — opens a test level that has no exit` | `TestIsometricScene.tscn` |
| Edelia's Moon Base (3) | `Experimental — always locked today` | requires mission 2, which never completes |
| Voeter K05M: Assault (4) | `Proposed — a menu entry without a level` | its `scene_path` names a file that does not exist; described as "Stub Mission" |
| Voeter K05M: Infiltration (5), Mines (6), Ore Processing Facility (7) | `Experimental — placeholder, always locked today` | the same test level; "Stub Mission" |
| Race: First Cup | `Implemented — cannot be opened from the hub` | its `scene_path` is an absolute path on one computer |

`docs/game-structure.md` → *Known problems* describes these; the section may link there once.

### 2.7 The automatic check: links

`tests/integration/test_docs_integrity.gd`, `extends GutTest`, in the style of `tests/integration/test_enemy_docs.gd`: every check is a function that returns `Array[String]` messages, and every check has a made-up failing case. The header comment says what it cannot do: tell whether a sentence or a status is true.

- `_living_docs()`: walk `res://` with `DirAccess` (hidden folders are skipped by default), skip `addons`, `graphify-out`, and under `docs` the folders `plans`, `epics-done`, `ideas`, `superpowers`. Assert it finds more than 60 files.
- `_prose_lines(text)`: the lines with fenced blocks blanked, keeping line numbers. A fence closes only on the same character with at least the same length, so a three-backtick fence inside a four-backtick one is content.
- `_slugs(text)`: heading anchors as GitHub makes them: link text only, lower case, every character that is not a letter, digit, `_`, `-` or space removed, each space to `-`, repeats get `-1`, `-2`.
- `_link_messages(path, text)`: every inline link that is not external (`scheme:`), with inline code removed first. A link whose text is only code (``[`x.md`](x.md)``) then has empty text, `[](x.md)`; the pattern must still match it. The target is relative to the file, may be a folder, may carry a title (`"…"`); an anchor into a `.md` must be one of its slugs. Message: `docs/x.md:12: no such file ../y.md` or `… no heading #z in y.md`.

If a new page of this epic has a dead link, fix that page: a page that does not exist yet must be named in backticks.

Prove the size first: a Python version over today's 75 files finds 345 links and exactly two broken ones, `docs/architecture/modules/global.md:1275` and `:1309`. Both say `../open_space.md` and must say `open_space.md`. Fix those two (text and target); fix nothing else in that file.

The template check also lives here: `docs/standards/templates/enemy.md` must contain the constants `HEADING`, `VERB_PREFIX` and `GAPS_PREFIX` read from the script `res://tests/integration/test_enemy_docs.gd` (`load(…).HEADING`), and table rows numbered 1 to `ROWS`. If the enemy gate changes, the template then fails.

Rejected: a Python or shell script, because the gate runs only GUT and cannot be changed; and an outside link checker, a new dependency that would also stay out of the gate.

### 2.8 The automatic check: the index

Added to `tests/integration/test_docs_integrity.gd`, over `res://docs/game-reference.md`. Tables are read per `## ` heading; a row has exactly four cells, split on `|` but not on `\|`.

1. **Complete and not stale.** For each roster, the ids in its sections (first backticked word of the name cell) equal the ids from the code: a missing id, an unknown id and a double id are each a message.

| Section headings | Ids from | At least |
|---|---|---|
| `Enemy ships`, `Stationary enemies`, `Bosses` together | folders of `res://assault/scenes/enemies` | 21 |
| `Hazards` | folders of `res://assault/scenes/hazards` | 8 |
| `Structures` | folders of `res://assault/scenes/structures` | 2 |
| `Allies` | folders of `res://assault/scenes/allies` | 1 |
| `Racers` | folders of `res://assault/scenes/race/racers` | 4 |
| `Race track pieces` | `.tscn` files in `res://assault/scenes/race/track` | 5 |
| `Main weapons` | `UpgradeState.ALL_IDS` | 5 |
| `Sub-weapons` | `SubWeaponResource.ALL_IDS` | 2 |
| `Ship modules` | every id in `ShipModuleState.SLOT_MODULES` except `&""` | 15 |
| `Pickups` | `.tscn` files in `res://global/pickups/scenes` | 10 |
| `Interactables` | `.tscn` files in `res://global/interactables/scenes` | 1 |

2. **Known sections.** Every section with a table is in the roster list or in the list of sections without a roster: `Enemy weapons`, `Player characters`, `Permanent upgrades`, `Lore logs`, `Destinations and missions`, `Gameplay systems`. Each listed section exists and has a row.
3. **Status.** The cell is one of the four labels, alone or followed by ` — ` and a note.
4. **Document.** The cell is exactly one Markdown link or exactly `not documented yet`. (That the link works is already covered by the link check.)
5. **Same status in both places.** When a row links to a whole file (no anchor) that has a line starting `**Status:**`, both labels are equal; notes may differ.

No enemy scene is instantiated: folder names are enough, and `test_enemy_docs.gd` already checks they are enemies. Messages tell the reader what to do: `docs/game-reference.md: no row for the ship module 'x' under '## Ship modules' - add one (docs/standards/documentation.md)`. Gameplay systems are not swept, because the code has no list of them; do not invent one from the autoloads.

t4 adds the reader, checks 1 to 5 and the rosters of its own sections. t5 adds the remaining rosters and the full lists of sections. Between the two, only sections that exist by then are required.

### 2.9 The discrepancy record

`docs/discrepancies.md`: at most 10 lines of rules, then two tables.

Rules on the page: a row is added when a document and the code disagree and it is not fixed in the same change; the row leaves when it is resolved, git keeps the history; the code is the source of truth, but when the code may be the side that is wrong the row goes under *Undecided* and the owner decides. `docs/discovered-bugs.md` is a closed log and is not used for this; live player-facing problems are in `docs/game-structure.md` → *Known problems*.

```markdown
## The document is wrong

| Document | It says | The code does | Found |
|---|---|---|---|

## Undecided: the game may be wrong

| Where | What does not match | What has to be decided | Found |
|---|---|---|---|
```

- *Document* links to the file. *The code does* names the file and setting in backticks, without a line number (they go stale). *Found* is a date.
- **Content:** section 5 of `docs/plans/cmy68mrz002q7pk2xlnkzetnm/1-context.md`. 5.1 goes in the first table, except the racers' 10 shield charges, which are undecided. 5.2 goes in the second table.
- **Check every row again in the code** before writing it; the marks in that file say which were checked twice. Drop a row that no longer holds and say so in the report. Also settle its two open points: whether `RaceAsteroid` still hurts by contact, and which code comments still name the deleted `EnemyPathMover` (one row, listing the files).
- Leave out what this epic fixes itself: the two broken links in `global.md` (already fixed by t2) and the GUT patch count in `PROJECT.md` (t9). The rows for the big asteroid and for scoring are written; t7 and t8 remove them.
- **When the page exists**, search the living documents for `docs/discrepancies.md` in backticks, above all `docs/standards/documentation.md`, and turn each mention into a link. Add the page's row to `docs/README.md`.
- One row per cause. The Isac document's two wrong numbers are one row.

### 2.10 The skill

`.claude/skills/game-documentation/SKILL.md` replaces `.claude/skills/updating-project-docs/`. At most 200 lines. It holds procedures only; the rules stay in `docs/standards/documentation.md`, which it links and tells the reader to open first.

**Frontmatter description** keeps every trigger of the old skill (adding, renaming, moving or deleting an entity, shared component, ship module, autoload, module or mechanic; moving a module's boundary; changing a convention written in `PROJECT.md` or `CLAUDE.md`) and adds: writing or updating any game document, looking for missing or outdated documentation, changing `docs/game-reference.md`, checking documentation links, recording an undecided or proposed mechanic. Under 1,000 characters.

**One short workflow per ability**

| Ability | Steps |
|---|---|
| Create a document | find its home by the location rule; pick the template; read the code; write; add or change its index row; run the check |
| Update a document | keep its section order; change the value in `## Stats` only; fix the pages that link to it; update the index row when status or name changed |
| Find missing or outdated documents | missing: rows with `not documented yet`, or whose link goes into `docs/architecture/` or `SHIP_MODULES.md`. Outdated: list the settings, classes and files a document names and compare each with the code (`tools/codegraph/q explain`). File dates do not show it: all six racer documents are newer than their code, and wrong |
| Keep the index | when a row is added, changed, removed; the four columns |
| Check links | the command for `test_docs_integrity.gd`, and what its messages mean |
| Separate decisions from proposals | is it in the code, in an approved plan, or only an idea? Pick the label; use the undecided marker; what goes in `## Proposals` and what in `docs/discrepancies.md` |

**After a structural change** (from the old skill, keep all of it):
- how to find the documents to change: classify the change, run `tools/codegraph/q affected <Class>` to list the files that depend on it (their modules are the documents to check), then search those module documents for the class name; do not read a 100 KB document end to end;
- pure tuning (a changed default) needs a document change only where a document names that value;
- which module document to change (directory map and mechanic section), when `PROJECT.md` changes, the integration recipe in `global.md` for a shared component, when `CLAUDE.md` changes (only the module map or a key convention; keep it lean), the entity's own document when added, changed, renamed, moved or deleted.

Add what it lacked: a new enemy owes an `ENEMY.md` with the checklist and a row in `docs/enemy-roster.md`.

**Do not carry over:** `EnemyPathMover`, "mirror `fang/RACER.md`", "do NOT commit" (git rules are in `CLAUDE.md`), and the inline template.

**Replace the name in all live places** and delete the old folder: `CLAUDE.md` (last section, also mention the index), `.claude/skills/feature-workflow/SKILL.md`, `docs/architecture/PROJECT.md` (*Keeping this current*), `global/ship_modules/SHIP_MODULES.md` (section 5), and one line in the running loadout epic's plan, `docs/plans/cmukamteg00e9p52xi2fuoxrx/3-plan.md` ("Finish with the `updating-project-docs` skill"). That last edit is a deliberate exception to "do not edit records", because that epic's remaining tasks read the line; skip it if `docs/epics-done/cmukamteg00e9p52xi2fuoxrx/` already exists. Other old mentions in `docs/plans` and `docs/superpowers` stay.

**Try it** on one real case per ability and give the six results in the task report. Undo trial edits that are not part of the epic.

Rejected: extending the old skill under its old name (it says "update", but must now also create, audit and index), and a second skill beside it (they would compete).

### 2.11 Converting the big asteroid document

`assault/scenes/hazards/big_asteroid/HAZARD.md` is rewritten with `docs/standards/templates/structure_hazard.md`, in place.

- Title `# Big Asteroid — the splitting boulder`, status `Implemented`.
- Every fact of the present file keeps a place: route movement, the one-shot rule that never triggers on a route, contact damage, how it is destroyed, the split (count, cone, speed factor, fallback, seeding), the score event for shards, files, the shared base script.
- The known error goes: the first paragraph calls the shards "faster"; they fly at half speed (`split_speed_factor`). Remove its row from `docs/discrepancies.md`.
- Numbers only in `## Stats`, each with its setting. Read them from `big_asteroid.gd`, `big_asteroid.tscn` and `asteroid_base.gd`.
- If the template does not fit, change the template (and say so), not the document's facts.

### 2.12 Converting the scoring rules

`git mv docs/scoring_guide.md docs/game/systems/scoring.md`, then rewrite it with `docs/standards/templates/system.md`. It is the first page under `docs/game/` and proves the location rule. `docs/assault-spawning-scoring-internals.md` stays where it is as the detailed implementation page; `## Implementation` is a short list of owner scripts, signals, the data resource, tests and a link to it.

- `## Design` keeps all rules and player tips: combo, what breaks it, wave bonus, bonus drones, skill challenges, survival, asteroid shards, stars, unlocking by score, the HUD, the debrief.
- `## Stats` has three tables:
  1. *Settings*: the fields of `ScoreConfig` (`global/resources/score_config_default.tres`).
  2. *Base points*: one row per target with its id in backticks. This page's subject is the comparison, so the table is allowed.
  3. *Values set per level or mission*, with the setting for each: the two skill challenges of level 1 (`clean_bonus`, `partial_bonus`, `duration`, `trigger_time` of `SkillChallengeResource`, in `level_1_layout.tscn`; a field the scene does not write has the script's default), the star thresholds (`star_2_score`, `star_3_score` of `AssaultMissionResource`) and the score a mission asks for (`required_score`, `required_score_mission`, `required_mission`).
- The worked examples (combo by kill, wave bonus by size) stand under these tables in `## Stats`, marked as examples. A number that belongs to another element, such as how many shards a big asteroid leaves, is a link to that element's document.
- Fix what the audit found, reading the code again: Sniper and Gunship values and the missing roster; the combo at kill 50; the time to hit a Bonus Drone; what the Moon Base needs (mission 2 and the score on mission 1; mission 2 cannot be completed today, see `docs/game-structure.md` → *Known problems*). Check the worked examples. In the internals page fix only the statement that both skill popups are large. Remove those rows from `docs/discrepancies.md`.
- The two undecided scoring points (the player group name that stops popups appearing beside the ship; splits and wave bonuses) stay in `docs/discrepancies.md`; the page marks each with `> **Undecided:** `.
- Change the live links: `docs/architecture/PROJECT.md` (*Related docs*), `docs/architecture/modules/assault.md` (two places), the first lines of the internals page, the index row *Scoring and combo*, `docs/README.md`, and two pages this epic wrote: `docs/standards/templates/system.md` (its example link) and `docs/discrepancies.md`. Then search all living documents for `scoring_guide`: the check finds dead links but not a path in backticks. No hit may remain.

**One more check** in `tests/integration/test_docs_integrity.gd`, because copied numbers are what went stale: in the *Base points* table every enemy row's number equals `score_value` in `res://assault/scenes/enemies/<id>/<id>_config.tres`, and every enemy folder whose value is above zero has a row. Asteroid rows are not enemies and are listed as such in the test.

### 2.13 Entry points and closing

**`CLAUDE.md`** gets pointers and nothing else, at most 12 added lines, none removed:
- under *Full knowledge base*: "**What the game contains:** `docs/game-reference.md`" as a link;
- under *Where things live*: the writing rules and templates (`docs/standards/documentation.md`), and `docs/discrepancies.md`;
- one clause that `tests/integration/test_docs_integrity.gd` fails on a broken link in a living document or a missing index row.

**`docs/architecture/PROJECT.md`**: link the index and the standards at the top and in *Related docs*; correct "the two changes GUT needs" to three (they are listed in `addons/gut/LOCAL_PATCHES.md`). **`docs/game-structure.md`**: one link to the index.

**Two stale pages about records:** `docs/plans/README.md` describes `STATUS.md` and `5-progress.md`, which the `feature-workflow` skill dropped: describe today's files (`1-context.md`, `2-research.md`, `3-plan.md`, `4-review.md`, `review.json`, `tasks.json`) and say older directories hold the others. `docs/epics-done/README.md` lists 12 of 22 dossiers: add the missing ones in the same format, each from the first lines of its `REPORT.md`.

**`tests/README.md`**: one short entry for the new test: what it checks, what to do when it fails.

**Close the epic:** the dossier `docs/epics-done/cmy68mrz002q7pk2xlnkzetnm/` (`PRD.md`, `SOURCES.md`, `REPORT.md`, as the `feature-workflow` skill describes) with its own index row, and a `## Phase 1 - as built (<date>)` section in `docs/ideas/cmy68ho4g00wxqs2ygi46oxq3/DECISIONS.md`. The report gives the counts the next phase needs: rows per category, rows with `not documented yet`, rows that link into `docs/architecture/` or `SHIP_MODULES.md`, open discrepancies.

## 3. Build sequence

| Task | Builds | After |
|---|---|---|
| t1 | rules, seven templates, map of `docs/` | |
| t2 | link check, template check, two link fixes | t1 |
| t3 | discrepancy record | t1 |
| t4 | index part A with its checks | t2, t3 |
| t5 | index part B with its checks | t4 |
| t6 | the skill, old one removed | t5 |
| t7 | big asteroid converted with the skill | t6 |
| t8 | scoring converted with the skill, points check | t7 |
| t9 | entry points, record pages, dossier | t8 |

In t4 and t5 the check is written first and fails on the missing rows.

## 4. Test plan

All in `tests/integration/test_docs_integrity.gd`. Each test on real files also asserts a minimum count, so an empty sweep cannot pass.

### 4.1 Link rows (t2)

- `test_every_link_in_a_living_document_works`: no message over all living documents; more than 60 files and more than 200 links seen. Red before the two fixes in `global.md`.
- `test_a_dead_link_fails`: a missing file, a missing heading, a missing heading in the same file.
- `test_a_dead_link_with_only_code_as_its_text_fails`: ``[`gone.md`](gone.md)`` gives one message.
- `test_links_that_must_not_fail`: external links, `mailto:`, a folder, an image, a link with a title, a link inside inline code, inside a fence, and inside a three-backtick fence nested in a four-backtick one; and a dead link right after a closed fence is still found.
- `test_heading_anchors`: ``### 3.2 Player entity — `OpenSpacePlayerShip` `` gives `32-player-entity--openspaceplayership`; `### 4.6 EMPBlastModule — electromagnetic pulse` gives `46-empblastmodule--electromagnetic-pulse`; `## Enemy energy weapons (Phase 8)` gives `enemy-energy-weapons-phase-8`; the second of two equal headings ends in `-1`; a `# comment` inside a fence is no heading.
- `test_records_are_not_checked`: `docs/plans/README.md` is not in the list; `CLAUDE.md` and `docs/architecture/PROJECT.md` are.
- `test_the_enemy_template_satisfies_the_enemy_gate`, and a made-up template with row 9 missing that fails.

### 4.2 Index rows (t4, t5)

- `test_the_game_reference_lists_everything_the_code_has`: no message; every roster reaches its minimum.
- `test_a_missing_unknown_or_double_row_fails`: one message each; a row under the wrong heading counts as missing there and unknown where it stands.
- `test_a_bad_status_fails`: `implemented`, `Done`, an empty cell and `Implemented - x` (plain hyphen) fail; `Implemented` and `Implemented — placed nowhere` pass.
- `test_a_bad_document_cell_fails`: plain text, an empty cell, two links and `Not documented yet` fail.
- `test_a_row_needs_four_cells`: three and five cells fail; `\|` inside a cell does not split it.
- `test_an_unknown_section_fails`: a table under a heading that is on no list; a listed section that is missing.
- `test_a_status_that_differs_from_its_document_fails`: other label fails; same label with another note passes; a document with no status line passes.

### 4.3 Points rows (t8)

- `test_the_scoring_table_matches_the_configs`: no message over the real page; more than 20 enemies compared.
- `test_a_wrong_or_missing_points_row_fails`: a changed number, a missing enemy, an unknown id; an enemy worth zero may be absent.

### 4.4 What no test can show

Whether a sentence is true, a status is right, or the rules are clear. For the index tasks the report lists ten rows picked across categories, each with the source file it was checked against.

## 5. Risks

| Risk | Answer |
|---|---|
| The index is wrong on day one | rows are written from the code; ten rows are re-checked in the report; undecided goes to the record |
| The check blocks unrelated work | intended for broken links and new content; the message says which row to add and where |
| The loadout epic changes weapons meanwhile | the check reads the code's lists; statuses are read on the day |
| A remaining loadout task looks for the old skill | its plan line is updated in t6; `CLAUDE.md` and `feature-workflow` name the new one |
| A new page links to one that a later task creates | it is named in backticks until then; the creating task turns it into a link |
| Rules nobody reads | 200 lines at most, no reasoning in them; the skill sends the reader there |
| GUT time (221 s of 240 s) | text only, no scene loaded; the research prototype took 22 ms for the links |

## 6. Out of scope

- Later phases: writing or moving element documents, splitting `SHIP_MODULES.md`, archiving old plans, templates for racers, missions, interactables, allies and player characters (their places are decided in 2.2); shrinking `CLAUDE.md`, `.claude/rules/`, and the tracked personal files `.claude/settings.local.json` and `.claude/worktrees/`; coding standards (`docs/standards/gdscript.md`, for Godot 4.6).
- Fixing the game where it may be wrong, and correcting documents that this epic only records.

### 6.1 Answers to the plan review (round 1)

| Finding | Change |
|---|---|
| 1 t1 lacks the index section | t1 also gets 2.4; 2.2 point 10 names the columns |
| 2 links to pages that do not exist yet | rule in *For every task*; steps in 2.1, 2.4, 2.7, 2.9 |
| 3 size limit | 40 KB, about 145 rows |
| 4 elements without a place | table of homes in 2.2, with `interactables`, `missions` and `PLAYER.md` |
| 5 mission statuses | one label per mission in 2.6 |
| 6 numbers of the scoring page | third table in 2.12 |
| 7 links to the scoring page | two pages and a search added in 2.12 |
| 8 old skill | the three items are in 2.10 |
| 9 link reader | pattern note in 2.7, test row in 4.1 |

### 6.2 Coverage of the idea

| Idea section | Where |
|---|---|
| 1 Structure and grouping, shared concepts | t1 (2.1); individual documents: later phase |
| 2 Global game reference | t4, t5 |
| 3 Standards, templates, skill | t1, t6; proved by t7, t8 |
| 4 Smaller `CLAUDE.md` | later phase; pointers in t9 |
| 5 Code standards | later phase |
| 6 Preserve knowledge, statuses, discrepancies | rules in t1, record in t3 |
| 7 Stage 1 | done in the research; the target structure is 2.1 |
| 7 Stage 2 | t1, t4, t5 |
| 7 Stage 6 | links and index only: t2, t4, t5 |
