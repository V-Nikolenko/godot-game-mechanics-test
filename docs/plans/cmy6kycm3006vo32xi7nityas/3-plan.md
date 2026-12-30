# Claude Code harness and code standards: a short CLAUDE.md, scoped rules and Godot 4.6 coding rules

## Summary for the owner

**What will be different.** The game does not change. The instruction file that every AI session loads shrinks from about 118,000 characters to about 7,000. The knowledge in it moves to the page where it belongs, and nothing is dropped without a written record. The project also gets one page of coding rules for Godot 4.6.

**What gets built.** The coding rules, taken from how the project is really written. Seven short reminders that load only when matching files are opened. A new, short instruction file. Updated working instructions for the AI. An automatic check that keeps the file and the reminders small and their links working.

**Left out.** No game code is cleaned up. No new pages about enemies or systems. The long module pages are not split. The final check of the whole documentation system comes in a later phase.

**Main risks.** A detail could be lost in the move. So every short passage gets its own entry, a check refuses entries that cover too much or name a place that does not exist, and the old file is replaced last. A reminder can fail to load without any message, so the dangerous traps stay in the short file. The module pages grow a little.

**Choices for you** (the default is built unless you say otherwise):
1. How large may the instruction file get? *Default: 200 lines and 12,000 characters; a larger file stops the delivery.*
2. Five coding rules are new, not existing habit: code lines up to 100 characters and comments up to 120, think about splitting a script before 500 lines, shared code does not name code of one game mode, new comments without project history, no abstraction before a second user. The line rule is far from today's habit: about 3,600 of 66,000 lines break it, mostly comments. Accept the five? *Default: yes, for new code only and as advice, not as a check.*
3. May your personal Claude settings file and three empty leftover folders leave the project? *Default: yes. **Copy `.claude/settings.local.json` first**: your next pull deletes it. Put the copy back afterwards; it is then ignored.*
4. Who pushes after a board run? The instruction file says you do; the board says it does. *Default: write that the board commits and pushes.*
5. Will you shorten the line in the board's own prompt that tells every task to read two long files first? *Default: nothing happens without you; the closing report suggests a text.*

## For every task

**Goal of the epic.** `CLAUDE.md` becomes a short entry point; its knowledge moves to the page that owns it; code rules get one page, `docs/standards/gdscript.md`. **No game behaviour changes:** no `.tscn`, `.tres` or game `.gd` file is edited. The only `.gd` edits are `tests/integration/test_docs_integrity.gd` and comments in tests that cite `CLAUDE.md` or repeat a statement this epic corrects.

**Order.** t1 standards, t2 skills, t3–t11 move the knowledge area by area, t12 rule files and their check, t13 the new `CLAUDE.md`, t14 personal files, t15 closing check and report. Until t13, `CLAUDE.md` stays exactly as it is: **copy first, delete last.**

**Source.** The text being moved is `CLAUDE.md` and `docs/architecture/PROJECT.md` **at commit `1142efbe`**. All line numbers in this plan are lines of those versions. Read them with
`git show 1142efbe:CLAUDE.md | sed -n '127,129p'`, never from the working copy, which another epic may have changed.

**One home per fact**

| Kind of fact | Home |
|---|---|
| One enemy, boss, hazard, structure or weapon family, and the traps of its tests | its document (`ENEMY.md`, `HAZARD.md`, `STRUCTURE.md`, `MINES.md`, `BEAMS.md`) |
| Waves, routes, layouts, projectiles, level 1 | `docs/architecture/modules/assault.md` |
| Encounters, the hub and what is placed in it | `docs/architecture/modules/open_space.md` |
| Shared components, enemy AI, boss machinery, difficulty | `docs/architecture/modules/global.md` |
| Tests and gates that cover many things, test traps | `tests/README.md` |
| General code rules | `docs/standards/gdscript.md` |
| History: phase numbers, retired tests, one-time measurements | the finished epic's dossier in `docs/epics-done/` |

`PROJECT.md` is **not** a destination. Its bullets about single systems stay where they are, for the later phase about shared systems, and must not grow.

**New files of this epic**

| Path | Task |
|---|---|
| `docs/standards/gdscript.md` | t1 |
| `docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py` | t1 |
| `docs/plans/cmy6kycm3006vo32xi7nityas/migration/<area>.md`, one record per task | t1, t3–t11, t13 |
| `.claude/rules/{gdscript,scenes_resources,tests,enemies,projectiles_hazards,levels,open_space}.md` | t12 |

**Limits.** `CLAUDE.md`: 200 lines and 12,000 characters. A rule file: 40 lines and 4,000 characters. Never raise a limit to make a check pass; move text to its home.

**Truth**
- The code wins. Check a fact against the code before writing it into a document (`tools/codegraph/q explain <Class>`, then the script or scene).
- Where the page you edit already states the opposite of what you confirmed in the code, correct that sentence. Any other contradiction you meet gets a row in `docs/discrepancies.md`.
- Never invent a rule, a value or a reason.

**Writing.** Follow `docs/standards/documentation.md`: plain short sentences, present tense, real Markdown links between documents, lines of about 120 characters. In moved text drop phase numbers, task keys and "used to be". Existing headings stay as they are; links depend on them.

**Records are never edited:** `docs/epics-done/`, `docs/superpowers/`, `docs/ideas/` (only `DECISIONS.md` grows) and other plan directories. Name a page that does not exist yet in backticks; the task that creates it makes the links.

**Other epic.** The weapon-loadout epic may change the same documents between two tasks. Work from the files as they are on the day. Never undo its text.

**Gates to keep green:** `tests/integration/test_docs_integrity.gd` (links, index), `tests/integration/test_enemy_docs.gd` (an `ENEMY.md` may not name a deleted thing or a missing test), then the full `bash /agent/verify.sh`. GUT time stays within 240 s.

## 1. Scope check

### 1.1 What was re-validated

| Point | Result |
|---|---|
| Did phase 1 already do part of this? | No. It made `docs/standards/` ready and added pointers to `CLAUDE.md` |
| Is the research still right? | Yes. Since its source commit `1142efbe` neither `CLAUDE.md` nor a module document has changed |
| Added to the scope | `PROJECT.md` → *Conventions* gives up its general rules (21 of 46 bullets) and gets no migrated text. Five contradictions about the harness itself are fixed, because they stand in the text being moved |
| Changed in phase 1's decisions | One, as phase 1 planned: the home of code conventions is `docs/standards/gdscript.md`, no longer `PROJECT.md` |
| Checked for this plan | The areas (table in 3.3) cover all 611 lines of the old file exactly once. The script in 4.1 was run with good and with lazy records. A rule whose frontmatter is not closed was loaded in **every** session, with no message: the reason for the check in 5.2 |

### 1.2 Requirements and where they are met

| Requirement | Task |
|---|---|
| Idea §4: review and reduce `CLAUDE.md`, clear structure | t13 |
| Idea §4 and §6: move everything, lose nothing, record it | t1, t3–t11, t13 |
| Idea §4: rules, skills, other configuration | t12, t2, t14 |
| Idea §5: coding standards, all twelve listed areas, no monoliths, no overengineering | t1 (table of areas in section 2.1) |
| Idea §5: easy to discover | t1, t2, t12, t13 |
| Idea §7 stage 4: files refer to each other correctly | t1, t2, t12, t13 |
| Idea §7 stage 4: the documentation skill | done in phase 1; updated in t2 |
| Idea §7 stage 5 | t1 |
| Expected result 7, 8 and the harness part of 9 | t13, t1, t15 |
| Phase scope: check on size and links | t12, t13 |
| Phase scope: personal files | t14 |
| Phase scope: verify that Claude Code loads rules and skills | t15 |
| Idea §1, §3, stage 3 (element and system documents) and stage 6 | later phases |

### 1.3 Alternatives rejected

- **All detail into scoped rules.** It would be a second description of the game beside the documents. A rule also does not load when an agent uses only the code graph, `sed`, the Godot MCP or a multi-file command.
- **No rule files.** Then nothing reminds an agent that opens `carrier_brain.gd`.
- **`CLAUDE.md` files in subfolders.** They cannot cover a file type or several folders at once.
- **One big "conventions" page.** That is what `PROJECT.md` has become: 68 KB of bullets.
- **Deleting per task.** An interrupted epic would leave holes. Copying first keeps the harness working at every moment.
- **One migration task.** 118 KB, checked fact by fact against the code, does not fit one session. The largest area here is 23 KB, and most of that one is already in its home.

### 1.4 Answers to the plan review

| Finding | Answer |
|---|---|
| 1. The check on the move accepts an empty answer | Fixed, stricter than suggested. A row must quote the words its passage begins with, may stand for at most 1,000 characters whether it is one line or many, and must name a page and a heading that exist. `stays` is accepted only in the last record (3.1, 3.2, 4.1) |
| 2. Wrong numbers and a hidden rule | All numbers counted again, with the way of counting written down (2.1). The hint about 50 lines is dropped, so exactly five rules are new. Checking the other rules found more: 14 scripts put `extends` first, states of players run on drawn frames, player weapons use the global random functions. The rules and the table say so now |
| 3. Own class as a type | Normal; the type is left out only when the leak check reports a leak (2.1, section 11 of the standards) |
| 4. One skill in the wrong task | Moved to t2 (5.4) |
| 5. Ignored files | `--no-index`, full folder names and `tools/codegraph/README.md` (5.5) |
| 6. Leak texts | Both added, and a third one in `test_level_1_sequence.gd` (4.10); the common rules allow it |
| 7. The draft | Both sentences corrected in `claude-md-draft.md` |
| 8. The list of areas | Table in 2.1; how a system is extended stands in section 3 of the standards |
| 9. Saving scenes again | One sentence in section 1 of the standards |
| 10. Map of documents | Row changed in t1 (2.3) |

## 2. Coding standards

### 2.1 The page `docs/standards/gdscript.md`

One page for people and agents, under 250 lines, in the style of `docs/standards/documentation.md`: numbered `##` headings, a rule, a short reason, a project example, and the test that checks it where there is one. It links to `docs/architecture/modules/global.md#5-integration-recipes--how-to-add-x-to-an-entity` for how to wire a component and does not repeat recipes.

**Mark the source of a rule** only where it is not existing practice: `(Godot)` for the engine's guidance the project does not, or not fully, follow; `(new)` for a rule of this phase. Exactly five are new: the line lengths, the 500-line signal, `global/` not naming mode code, comments without project history, no abstraction without a second user.

**Before writing a rule, open an example in the game scripts.** The table below was checked against the code, but the code decides: a rule without a mark needs an example that exists. If there is none, mark it `(Godot)` when Godot's documentation says it, otherwise drop it. Do not add a sixth `(new)`.

**The areas the owner asked for**, and the heading that covers each:

| Area | Heading |
|---|---|
| Godot architecture and scene organisation | 1, 2 |
| Reusable components, composition over inheritance | 3 |
| Separation of responsibilities | 4 |
| Signals and event-driven communication | 5 |
| Resource-based data | 6 |
| State machines and gameplay logic | 7 |
| Naming and formatting | 8 |
| Type safety and static typing | 9 |
| Performance | 10 |
| Coupling between systems | 11 |
| Separation of logic, presentation and UI | 12 |
| Reusability and extensibility of gameplay systems | 3 (how a system is extended), 11 |
| No monolithic scripts, no tightly coupled scenes | 2, 4, 11 |
| No overengineering | 13 |

Headings are fixed, because `CLAUDE.md` and the rule files link to them:

| Heading | Rules it holds |
|---|---|
| `## 1. Godot version` | 4.6, Forward+, viewport 1280 × 720. The original idea says 4.5; the project runs 4.6. What differs from 4.5: a scene saved by the 4.6 editor gains a unique id per node (36 of 201 scenes have them), so never re-save scenes in bulk or as a side effect. Godot suggests one commit that upgrades all project files; that is a separate decision for the owner, never part of another task. Since 4.5 `duplicate(true)` no longer copies resources of other files; `duplicate_deep()` is the explicit form; flat configs avoid the question |
| `## 2. Scenes and folders` | Folder per game mode, then per entity; script, scene, config and document lie together. A scene works alone: what it needs is passed in by its parent (`setup(...)`, an export), not fetched upwards. A child may ask its direct parent; it does not reach for the parent's parent, and nothing uses a `/root/` path. Code the editor calls (`@tool`) reads an enemy scene through `PackedScene.get_state()` and never instantiates it: enemy roots are not `@tool` |
| `## 3. Components and inheritance` | Build entities from `global/components/`. Inherit only for a true family (`BaseEnemy`, `ShipModuleBase`, `WeaponBehavior`). One component, one job, configured from outside, reports by signal. **How a system is extended:** a new thing opts in by answering a question by method, and the asking code does not change (`Bullet.is_high_impact()` asked by `ArmorPlate`, `Wreck.stops_enemy_rounds()` asked by `EnemyBullet`); a new kind is a new scene, resource or subclass of the family; an enum grows at the end |
| `## 4. Responsibilities and size` | The root wires, the brain decides, the mover moves. A script past 500 lines is a signal to split along a responsibility before adding more `(new)`; not a gate |
| `## 5. Signals` | Down by call, up by signal. Named in the past tense when something happened `(Godot)`. Declared with exactly the arguments it is emitted with (`test_signal_emit_arity.gd`). Connected by reference; by name string only where just a `Node` is known. `EventBus` only across systems that cannot know each other |
| `## 6. Data in resources` | Tuning lives in a `Resource` (`*_config.tres`); the `.tres` wins over the scene. **What `load()` / `preload()` returns is shared: never write to it.** `ShipConfig.privatise()` gives each entity a private, flat copy (`test_config_instance_isolation.gd`). `collision_damage` must be re-applied in `_ready()`. Difficulty is applied once to the copy. Coordinates of waves and spawns are design units (640 × 360), scaled by `ArenaCamera.WORLD_SCALE`: never pre-multiply. Every physics layer bit has a name and a `CollisionLayers` constant. UIDs are minted, never typed or copied. Unlockable content needs a pickup in the world |
| `## 7. State, time and randomness` | Players and racers: `StateMachine` with one `State` per file. Enemies: `EnemyBrain` with `EnemyMover`, or an `enum` phase. An enum whose values are stored or compared as numbers only grows at the end. **Enemies, enemy weapons, levels and encounters** count `delta` on the physics tick, over at `x <= 1e-6`; no `Timer`, `_process` or `create_timer()` decides when an enemy acts or a level moves on. `Timer` nodes are fine for the player's cooldowns and for effects. A wait that can be abandoned uses a deadline, not a `SceneTreeTimer`. Enemies, levels and encounters draw from their owner's seeded `RandomNumberGenerator`; effects and the spread of the player's shots may use the global functions |
| `## 8. Names and formatting` | Godot's style guide: `snake_case` files and functions, `PascalCase` classes, `CONSTANT_CASE`, `_private`, tabs, `and` / `or` / `not`. File name matches the class. `class_name` before `extends`. Ids are `StringName`. `##` comment on a class and on exports. A comment says why, not which phase or task `(new)`. New code lines up to 100 characters, comments up to 120 `(new)` |
| `## 9. Types` | Every variable, parameter and return is typed. Typed `Array[...]` when the element type is known; typed `Dictionary[..., ...]` too `(Godot)`: no game script does it yet. `as` turns a wrong type into `null` silently: use a typed variable when the type must hold, `as` only when `null` is handled `(Godot)` |
| `## 10. Performance` | Measure first `(Godot)`. Pool what is fired often (link `docs/BULLET_POOL.md`). Nothing prints per frame or per hit unless `OS.is_stdout_verbose()`. Keep a reference to a fixed node instead of looking it up every frame `(Godot)`; asking a group for things that come and go is normal here |
| `## 11. Coupling and ownership` | `global/` does not name code of a mode `(new)`. Ask a question by method (`has_method("is_armored")`), not by class; put the answer's meaning at the place that asks. Find the mode through `EnemyWorld`. **One writer:** of an enemy's motion (`EnemyMover`, taken over by a `RouteFollower`), of the open-space ship's `rotation` (`ShipTurnController`, others call `face_instant()`), one line that reads the mouse. **One owner per projectile:** a `BulletPool`, or it frees itself. Scripts that name each other by class can form a cycle that leaks at exit (the reason `laser_tender.gd` names neither `RouteFollower` nor `WaveManager`). A script that uses its own class as a type is normal (`Array[FighterBrain]` in `fighter_brain.gd`, `Array[Wreck]` in `wreck.gd`); only when `scripts/check-test-leaks.sh` reports a leak, leave the type out, as `enemy_mine.gd` does |
| `## 12. Logic, presentation and UI` | Rules live in components, brains and autoloads. Effects, lights and sounds react to signals. UI listens to `EventBus` or an autoload and sends requests; it holds no game rule. An autoload only for data needed everywhere `(Godot)` |
| `## 13. When not to abstract` | No base class, signal, setting or component before a second user exists `(new)`. Prefer the plain solution inside one script to a framework. Three similar lines are fine |
| `## 14. Where the code differs today` | The table below, with one sentence before it: these rules are for new and changed code; nobody refactors only to comply |

Content of section 14. Counted on 2026-12-28 over the 450 scripts (65,857 lines) in `assault`, `open_space`, `infiltration`, `global`, `boot`, `cutscenes` and `dialog`; a tab counts as one character. Write this sentence into the page, and the rounded numbers:

| Rule | Today |
|---|---|
| Code lines up to 100 characters, comments up to 120 | About 900 code lines and 2,700 comment lines are longer. (Over 100 characters, code and comments together: about 5,600) |
| Think before 500 lines | 30 scripts are longer, mostly enemy brains; the largest, `fighter_brain.gd`, has 2,360 |
| `global/` does not name mode code | about 20 scripts do, among them `boss_reinforcements.gd` and `player_menu.gd` |
| No reaching for the parent's parent | `armor_plate.gd:147`, `mine_wake.gd:33-34`, and the last fallback of `BulletPool` |
| Signals connected by reference | 10 connections by name, where only a `Node` is known, for example `encounter.gd:166` |
| Signal names in the past tense | some are not, for example `state_transition`, `movement_lock`, `action_single_press` |
| Levels and gameplay count on the physics tick | `skill_challenge_runner.gd:46` ends a skill challenge with `create_timer()`; a `LaserRay` without `physics_clock` uses timers; `ScrollController` and the combo window of `ScoreTracker` run in `_process` |
| States run on the physics tick | `StateMachine` calls `process_physics()` from `_process`, so the states of players and racers run on drawn frames |
| File name matches the class | 21 do not |
| `class_name` before `extends` | 14 scripts in `infiltration/` have the other order |
| `and` / `or` / `not` | 8 lines use `!` or `&&`, among them `dash_state.gd` and `movement_controller.gd` |
| Every variable, parameter and return is typed | about 30 places are not, for example in `weapon_state.gd` and `state_machine.gd` |
| Typed `Array` and `Dictionary` | about 140 declarations with a plain `Array`, 260 with a plain `Dictionary`; no typed `Dictionary` at all |
| Comments without project history | about 600 mentions of a phase |

A number that looks wrong is counted again before it is written.

### 2.2 `PROJECT.md` gives up its general rules

In `docs/architecture/PROJECT.md` → `## Conventions`, these bullets (line of the bullet at `1142efbe`) move into `docs/standards/gdscript.md` and are deleted there. What a bullet says beyond the rule goes to the module document named, unless it is there already.

| Lines | Bullet | Section of the standards | Rest of the detail |
|---|---|---|---|
| 85 | Engine | 1 | — |
| 86–91 | Assault level time runs on physics ticks | 7 | `assault.md` → *The level clock* |
| 92–95 | Editor-callable code | 2 | `assault.md` → *Level layouts* |
| 111–113 | Composition over inheritance | 3 | — |
| 114–134 | Config-driven enemies | 6 | `global.md` → *`ShipConfig` and per-instance config resources*, *Enemy difficulty* |
| 135–140 | One writer of its motion | 11 | `global.md` → *Enemy AI* |
| 272–276 | Brains tick on physics | 7 | `global.md` → *Enemy AI* |
| 277–283 | The mode is declared by the world | 11 | `global.md` → *Enemy AI* |
| 284–290 | Collision layers have names | 6 | `global.md` → *CollisionLayers* |
| 291–297 | The mouse is read in one line | 11 | `open_space.md` §3.2.1 |
| 298–300 | One writer per transform | 11 | `open_space.md` §3.2.1 |
| 301–304 | State machines | 7 | `global.md` → *State machine* |
| 305–310 | Signal arity | 5 | — |
| 311–314 | Logging | 10 | — |
| 315–316 | Coordinates | 6 | — |
| 317–326 | Unlockable content needs a source | 6 | `tests/README.md` → the two unlock gates |
| 327–345 | Projectile lifetime | 11 | `assault.md` → *Projectiles & bullet pool* |
| 418–428 | Timers inside coroutines | 7 | `tests/README.md` |
| 429–439 | Resource UIDs | 6 | `tests/README.md` |
| 605 | Git | — | stays in `CLAUDE.md`; delete the bullet |

- The heading `## Conventions` **stays**: `game-reference.md` links to it. Under it goes one sentence: general code rules are in the coding standards (link), the bullets below describe single systems and wait for their own pages, new text does not go here.
- The *Testing* bullet (346–417) belongs to t11. Do not touch it. All other bullets stay unchanged.
- **Correct while moving:** the bullet on coroutines says the gate cannot see leaked objects. That is no longer true: step 3 of `/agent/verify.sh` fails on `ObjectDB instances leaked` and `resources still in use`.
- Then search the living documents for a mention of a moved bullet (`PROJECT.md` near the words *Conventions* or *convention*) and point it to the standards. `docs/discovered-bugs.md` is a closed log: leave it.

### 2.3 Making the standards easy to find

- `docs/README.md` → table *Current*: a row for `standards/gdscript.md`, "How is game code written?". The row of `architecture/PROJECT.md` now asks only "How is the code built?".
- `docs/standards/documentation.md`, section 1: the row *Project-wide code conventions* links to `gdscript.md`. Add two rows: *An instruction every AI session needs before it opens a file* → `CLAUDE.md`, only that; *A reminder for one area of files* → `.claude/rules/`, in backticks until t12 creates it.
- `docs/architecture/PROJECT.md` → *Related docs*: a line for the standards.
- `CLAUDE.md` (t13), the rule files (t12) and the skills (t2) link to it in their own tasks.

## 3. How the knowledge moves

### 3.1 The method

For your area, the lines given in your part of section 4:

1. Run `python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py names <your lines>`. It prints every backticked name of these lines that **no** living document has. Those are the facts most likely to be missing. A name can also be missing only because it is spelled differently (`HeavyGunship.armed_mount(part)` against `armed_mount()`).
2. Take the source text sentence by sentence. For each fact, find the place in its home where a reader would look, and **read that place**. A shared name is not proof that the fact is there.
3. Choose one fate:

| Fate | When | Column *Home* in the record |
|---|---|---|
| `already there` | the home says it completely | link text: page → heading |
| `merged` | the home had part of it; you completed that sentence or paragraph | page → heading |
| `moved` | the home had nothing; you added it under the heading where it belongs | page → heading |
| `history` | phase numbers, retired tests, how something used to be, one-time measurements | the dossier that has it; if none has, quote the sentence in the record under `## Kept here` |
| `wrong` | the code says otherwise | what is true, with file and name |
| `stays` | used only by t13 | `CLAUDE.md` |

4. **Instructions are facts too**: "never", "always", "a new X owes Y", "a test row that … must …". They are the text most worth keeping. Put them where someone doing that work reads: the test traps of one enemy in its *Tests* section (or the section that names its tests), rules for writing a layout in the layout section.
5. Write the record, `docs/plans/cmy6kycm3006vo32xi7nityas/migration/<area>.md`: a title, then one table. The columns are exactly these four:

```markdown
| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 127 | The Heavy Gunship (Phase 10 t4) is the gunship rewritten | already there | heavy_gunship/ENEMY.md → Parts |
| 127 | Build its exit-probe calls only through | moved | heavy_gunship/ENEMY.md → Behaviour |
| 128 | Its phases (t5; a `PhaseDriver` ladder | merged | heavy_gunship/ENEMY.md → Behaviour; global.md → Boss phase ladder |
```

   - **Lines:** one number or one range (`62-64`), nothing else.
   - **Begins with:** the first words of the passage, copied from the first of these lines (8 characters or more; backticks and asterisks do not matter). A row stands for the text from there to the next row's beginning, or to the end of its lines.
   - **A row stands for at most 1,000 characters.** Start a new row wherever the subject, the fate or the home changes; a line of 6,000 characters needs many.
   - **Home** for `already there`, `merged` and `moved`: `page → place`. The page is written so that only one page fits (`carrier/ENEMY.md`, `tests/README.md`); the place is words of a heading or of a bold opening on that page. Two homes are separated by `;`.
   - A pipe inside a cell is written `\|`. A blank line needs no row.
6. Run `python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py coverage <your lines>`. It must print `coverage: ok`.
7. Run the `names` command again. Each name still printed belongs to a passage whose row says why.

**Merge, don't append.** Most of the text is already in its home. If your area adds more than about 4 KB to one page, you are probably writing a second copy: look again. Do not add a section called "from CLAUDE.md". Report the size of each changed page before and after (`wc -c`).

`already there` may point to a system bullet of `PROJECT.md`; those stay in this phase. Never add text to `PROJECT.md`.

### 3.2 What the script checks

`docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py` is written by t1. Run it from the repository root.

| Command | Result |
|---|---|
| `names <lines>` | backticked names of these lines that no living document has |
| `coverage <lines>` | `coverage: ok`, or one message for each fault: text without a row; a row that does not quote its first line; a row for more than 1,000 characters; an unknown fate; a page or place that does not exist; `stays` outside `entry_page.md` |
| `coverage` | the same for all 611 lines and all records together |

A home is checked again on every run, so a heading renamed later is reported too: correct the row.

The script proves that somebody went through the text in small steps and named a real place. It does not prove that the fact stands there or was understood. Reading the place is your work. Never change the script or widen a limit to make a record pass.

### 3.3 The areas and their lines

Every one of the 611 lines of `CLAUDE.md` at `1142efbe` belongs to exactly one area. "Names" is what the script prints today.

| Section | Task | Record | Lines | Characters | Names |
|---|---|---|---|---|---|
| 4.1 | t1 | `code_rules.md` | 46, 48–55, 71–88, 521–529 | 3,100 | few |
| 4.2 | t3 | `projectiles_enemy_duties.md` | 56–70, 89–115, 142–146, 254, 272–284 | 7,500 | 3 |
| 4.3 | t4 | `carrier_gunship.md` | 127–129, 131–136 | 12,300 | 24 |
| 4.4 | t5 | `bosses_wrecks.md` | 47, 116–126, 137–141, 147–178 | 11,400 | 17 |
| 4.5 | t6 | `hazards_mines_beams.md` | 179–221 | 10,000 | 3 |
| 4.6 | t7 | `jamming.md` | 222–246 | 7,700 | 7 |
| 4.7 | t8 | `routes.md` | 255–259, 474–486 | 11,200 | 20 |
| 4.8 | t9 | `layouts.md` | 247–253, 260–265, 442 | 9,900 | 5 |
| 4.9 | t10 | `encounters_hub.md` | 130, 266–271, 443–462 | 13,100 | 7 |
| 4.10 | t11 | `tests.md` | 285–441, 463–473, 487–520 | 23,600 | 14 |
| 5.3 | t13 | `entry_page.md` | 1–45, 530–611 | 8,400 | — |

## 4. Each area in detail

### 4.1 General code rules (t1)

- Lines for the script: `46,48-55,71-88,521-529`. Record: `migration/code_rules.md`.
- Home: `docs/standards/gdscript.md`; UIDs also `tests/README.md` → *Never run the Godot MCP `update_project_uids` tool* (complete today); steering `open_space.md` §3.2.1.
- Line 82 says simpler enemies use `enum` phases only. True today: an enemy has a brain and a mover, or phases. Fate `wrong`.
- Add to the same record a second table for the `PROJECT.md` bullets of section 2.2, with `P85`, `P86-91`, … in the first column. The script skips those rows; they are for the reader.
- Save this as `docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py`, unchanged. It was run on this repository while planning, with plain Python 3: a complete record of 154 rows passes; one row for the whole file, one row for line 129, a wrong quote, a gap, a heading that does not exist and a misplaced `stays` each fail.

```python
"""One-time check of the CLAUDE.md migration. Run from the repository root:
  python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py names 127-129,131-136
  python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py coverage [127-129,131-136]"""
import pathlib, re, subprocess, sys

SOURCE = "1142efbe"
RECORDS = pathlib.Path(__file__).resolve().parent / "migration"
NOT_LIVING = ("addons/", "docs/plans/", "docs/epics-done/", "docs/ideas/", "docs/superpowers/")
FATES = {"moved", "merged", "already there", "history", "wrong", "stays"}
MAX_PASSAGE = 1000  # characters of the old file that one row may stand for


def git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


def numbers(text: str) -> set[int]:
    out: set[int] = set()
    for part in text.split(","):
        first, _, last = part.strip().partition("-")
        out.update(range(int(first), int(last or first) + 1))
    return out


def plain(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[`*]", "", text)).strip()


def living() -> dict[str, str]:
    paths = [d for d in git("ls-files", "-co", "--exclude-standard", "*.md").splitlines()
             if d != "CLAUDE.md" and not d.startswith(NOT_LIVING) and pathlib.Path(d).exists()]
    return {d: pathlib.Path(d).read_text(encoding="utf-8") for d in paths}


def home_problem(home: str, docs: dict[str, str]) -> str:
    """Empty when every `page → place` names one living page and a heading or bold opening in it."""
    for part in home.split(";"):
        page, arrow, place = (plain(p) for p in part.partition("→"))
        found = [d for d in docs if d == page or d.endswith("/" + page)]
        if not arrow or not place or len(found) != 1:
            return f"write `page → heading` with one existing page, found {len(found)} for '{page}'"
        places = re.findall(r"^#+ .*$", docs[found[0]], re.M) + re.findall(r"\*\*.+?\*\*", docs[found[0]], re.S)
        if not any(place in plain(p) for p in places):
            return f"no heading or bold opening '{place}' in {found[0]}"
    return ""


source = git("show", f"{SOURCE}:CLAUDE.md").splitlines()
wanted = numbers(sys.argv[2]) if len(sys.argv) > 2 else set(range(1, len(source) + 1))
docs = living()

if sys.argv[1] == "names":  # backticked names of these lines that no living document has
    text = "\n".join(t for d, t in docs.items() if not d.startswith(".claude/"))
    # A code span may wrap over a line end; lines that are not next to each other are not joined.
    chunk = "\n".join(source[n - 1] if n in wanted else "\n" for n in range(1, len(source) + 1)).replace("`" * 3, "")
    for name in sorted({re.sub(r"\s+", " ", m) for m in re.findall(r"`([^`]+)`", chunk)}):
        if name not in text:
            print("not found:", name)
    sys.exit()

lines = [""] + [plain(line) for line in source]  # from here: coverage
offset = [0]
for line in lines:
    offset.append(offset[-1] + len(line) + 1)  # offset[n] is where line n starts
problems: list[str] = []
rows: list[tuple[int, int, str]] = []
for record in sorted(RECORDS.glob("*.md")):
    for row in record.read_text(encoding="utf-8").splitlines():
        cells = [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", row)[1:-1]]
        if len(cells) != 4 or not re.fullmatch(r"\d+(-\d+)?", cells[0]) or not numbers(cells[0]) & wanted:
            continue
        span, quote, fate, home = numbers(cells[0]), plain(cells[1]).rstrip(" .…"), cells[2], cells[3]
        name = f"{record.name}: {row[:90]}"
        first = min(span)
        at = lines[first].find(quote) if len(quote) >= 8 or quote == lines[first] else -1
        if at < 0:
            problems.append(f"{name}\n    'Begins with' must quote line {first}, 8 characters or more")
            continue
        if not re.search(r"\w", lines[first][:at]):
            at = 0  # only a list sign stands before it
        if fate not in FATES or not home or (fate == "stays") != (record.name == "entry_page.md" and home == "CLAUDE.md"):
            problems.append(f"{name}\n    unknown fate, empty home, or `stays` outside entry_page.md")
        elif fate in ("moved", "merged", "already there") and (why := home_problem(home, docs)):
            problems.append(f"{name}\n    {why}")
        rows.append((offset[first] + at, offset[max(span)] + len(lines[max(span)]), name))
rows.sort()
reach = 0
for i, (start, end, name) in enumerate(rows):
    reach = max(reach, end)
    following = next((s for s, _, _ in rows[i + 1:] if s > start), reach)
    if min(following, reach) - start > MAX_PASSAGE:
        problems.append(f"{name}\n    stands for {min(following, reach) - start} characters, the limit is {MAX_PASSAGE}: split it")
for n in sorted(wanted):
    uncovered = [p for p in range(offset[n], offset[n] + len(lines[n])) if not any(s <= p < e for s, e, _ in rows)]
    if uncovered:
        problems.append(f"line {n}: no row for '{lines[n][uncovered[0] - offset[n]:][:60]}'")
print("\n".join(problems) or "coverage: ok")
sys.exit(1 if problems else 0)
```

### 4.2 Projectiles, armour, difficulty and what a new enemy owes (t3)

- Lines: `56-70,89-115,142-146,254,272-284`. Record: `migration/projectiles_enemy_duties.md`.

| Lines | Subject | Look here first |
|---|---|---|
| 56–70 | Difficulty: levers, floors, weapon scenes, heavies | `global.md` → *Enemy difficulty*; `tests/README.md` → *Difficulty in tests* |
| 89–115 | One owner per projectile, deflection, shields, plates, high impact, shove, ordnance that outlives its ship | `assault.md` → *Projectiles & bullet pool*; `global.md` → *Armour that deflects bullets …*, *Enemy shields*, *ContactProfile and ContactBlast*; `ram_corvette/ENEMY.md` |
| 142–146 | A wreck stops enemy rounds; hazards spawn deferred | `assault/scenes/hazards/wreck/HAZARD.md`; `global.md` → *Hazards* |
| 254 | How a pool finds its container | `global.md` / `assault.md`. `docs/BULLET_POOL.md` is known to be wrong here (row in `docs/discrepancies.md`): correct that sentence and remove the part of the row you resolve |
| 272–284 | What a new enemy owes: both-modes entry, checklist, roster row, outline, size class, light | `tests/README.md` → *Both modes*, `docs/standards/documentation.md`, `docs/enemy-roster.md` |

- **New short list.** A person adding an enemy has to collect these duties from five places today. Put one list `### What a new enemy owes` in `tests/README.md`, directly before *Both modes*: one line per duty with the test that fails and a link to the detail (config and difficulty map or `EXEMPT` reason, pool rule, both-modes entry, route actions, `ENEMY.md` with checklist, roster row, index row, contact damage and hurtbox rosters, outline and size class, light). No values. The rule file for enemies (t12) links to it.

### 4.3 The Carrier and the Heavy Gunship (t4)

- Lines: `127-129,131-136`. Record: `migration/carrier_gunship.md`.
- Homes: `assault/scenes/enemies/heavy_gunship/ENEMY.md` (127, 128, 131) and `assault/scenes/enemies/carrier/ENEMY.md` (129, 132–136). Their cues in level 1 (131–134): `assault.md` → *Levels & director*.
- Line 129 alone has 6,555 characters and line 128 has 3,134: split them by their bold openings and give each group a row.
- Traps that must be findable afterwards, each in the document's part about tests or the behaviour it concerns:

| Trap | Document |
|---|---|
| Every walk over a battery's mounts asks `armed_mount(part)` | gunship |
| Exit-probe calls are built only through `tests/helpers/ph10_exit_keys.gd` | gunship |
| A hand-ticked row with a boost starts with `await _fresh_idle_delta()`, and why | gunship |
| The gunship's body `collision_mask` is 0, and why | gunship |
| A new Carrier mount must be bound to `attack_gate_for()` | carrier |
| Every way the brain stops ticking calls `cancel_side_beams()` | carrier |
| Rows that need no beam write `side_beam_first_delay = 1e6`; a row that lowers the core to 240 HP in Open Space writes `ram_first_delay = 1e6` | carrier |
| `_spawn` in `test_carrier.gd` keeps the hangars quiet | carrier |
| `HullMounts/Stern` has its own random generator, and why | carrier |
| Ask `_panicking()`, never `phase == Phase.PANIC` | carrier |
| Retiming a wave near 65 s can fail `test_level1_patterns.gd` | carrier |

### 4.4 Bosses, destructible parts and capital wrecks (t5)

- Lines: `47,116-126,137-141,147-178`. Record: `migration/bosses_wrecks.md`.

| Lines | Subject | Look here first |
|---|---|---|
| 47 | Boss building blocks; the Dreadnought from shell to hub | `global.md` → *Boss phase ladder*, *Boss reinforcements*, *Capital-ship ram*, *Capital-ship exhaust trail*; `dreadnought/ENEMY.md` |
| 116–126 | Parts, parts with guns, line of sight of each gun | `global.md` → *Destructible parts of a large enemy*; the turret part of `assault.md` |
| 137–141 | The Space Fortress: geometry weapons, warnings, art | `space_fortress/ENEMY.md` |
| 147–154 | Capital wreck pieces; the heavy hulls crush wrecks | `assault/scenes/hazards/wreck/HAZARD.md`; `global.md` |
| 155–173 | Hulls against blasts, beams, wells, danger zones | `global.md` → *Hazards*; the *Hazards* sections of the four `ENEMY.md` |
| 174–178 | Support Ship sight, capital textures, smoke | `support_ship/ENEMY.md`, `wreck/HAZARD.md`, `global.md` → *Effects* |

- Known to be missing from every document today: a test row that wants a wreck to stay inside a heavy hull must free or disable its `HullCrusher`; hand-ticked movement rows of `test_space_fortress.gd` spawn through `_mover_spawn`.
- Also keep: never call a boss a "station" (Open Space has the Fortuna Space Station); escorts are announced on `EventBus.boss_escort_spawned`, never `enemy_spawned_orphan`; a turret brain passes `line_clear()` in `can_fire`, never in `tick()`; in a row with a wreck, `set_physics_process(false)` goes after `add_child()`.

### 4.5 Hazards, mines, beams and structures (t6)

- Lines: `179-221`. Record: `migration/hazards_mines_beams.md`.

| Lines | Subject | Look here first |
|---|---|---|
| 179–187 | Hazards are sampled by the body; segment hazards; their tests | `global.md` → *Hazards*; `assault.md` → *Hazards* |
| 188–201 | Mines, minefields, Mine Layer | `assault/scenes/projectiles/enemy_ordnance/mines/MINES.md`; `minefield/HAZARD.md`; `mine_layer/ENEMY.md`; `assault.md` → *Mines and the Mine Layer* |
| 202–213 | Beams, endpoint beams, the pulse ring | `assault/scenes/projectiles/enemy_beams/BEAMS.md` |
| 214 | Laser columns of level 1 | `assault.md` → *Levels & director*; `laser_ray/HAZARD.md` |
| 215 | Turret groups, shield generators, laser fences | `turret_group/STRUCTURE.md`, `laser_fence/STRUCTURE.md`, `shield_generator/ENEMY.md` |
| 216–218 | Twin-Laser Drones, Laser Tender, measured exits | `twin_laser_drone/ENEMY.md`, `laser_tender/ENEMY.md` |
| 219–221 | Where level 1 places them | `assault.md` → *Levels & director* |

- Traps to keep findable: a mine registers as a hazard on `launch()`, not in `_enter_tree()`; never name `EnemyMine` inside `enemy_mine.gd`; `tick()` is a beam's only clock, and a hand-ticked beam never casts; the real-player rows of `test_enemy_beams.gd` run at 4×, not 8×; a hand-ticked drone test clears the body's `collision_mask`; exit probes only through `tests/helpers/ph8_exit_keys.gd`; what never goes in an `ENEMIES_CLEARED` section.

### 4.6 Jamming, EMP and the Hacker Frigate (t7)

- Lines: `222-246`. Record: `migration/jamming.md`.

| Lines | Subject | Look here first |
|---|---|---|
| 222–227 | The ability lock and its signs | `global.md` → *Ability lock* |
| 228 | Seeking ordnance, hijacked rockets | `global.md` → *Seeking ordnance* |
| 229 | EMP: targets, `answers_emp()` | `global.md` → *EMP hook* |
| 230–233 | A turret group linked to a jammer | `turret_group/STRUCTURE.md`, `jamming_structure/ENEMY.md` |
| 234 | Jamming structures | `jamming_structure/ENEMY.md` |
| 235–236 | Hacker Frigate, Hijack Pulse | `hacker_frigate/ENEMY.md` |
| 237–246 | Level 1 placement; list of tests | `assault.md` → *Levels & director*; the documents above |

- In `global.md` these three are paragraphs with a bold opening inside *Hazards*, not headings: search for the words.
- Traps to keep findable: every EMP source asks `BaseEnemy.answers_emp()`; a mover-driven brain with a beam overrides `on_emp_started()`; a player rocket never hits another player rocket; a long Hacker movement row writes `first_pulse_delay = 1000`; exit probes only through `tests/helpers/ph9_exit_keys.gd`; a jammer in the hub is a direct child of `EnemyContainer`; no EMP source in Assault levels (layout rule L13).

### 4.7 Routes, cues and the level clock (t8)

- Lines: `255-259,474-486`. Record: `migration/routes.md`.
- Home: `docs/architecture/modules/assault.md`, sections *The level clock*, *Enemy routes*, *Flying a route*, *Cues and route actions*, *Route spawning*, *Asteroids, allies and the Bonus Drone on routes*. The part about one ship's cues also belongs in the section *On an Assault route* of its `ENEMY.md`; write it once and link.

| Lines | Subject |
|---|---|
| 255 | `RouteFollower`: the only writer of a route ship; camera shake left out; EMP on a route; cues |
| 256 | Level time on physics ticks; pending spawns; seeds; level lasers |
| 257 | The old path mover is gone (history; the test that guards it is `test_no_rails.gd`) |
| 258–259 | Route spawns; asteroids, allies, Bonus Drone |
| 474–479 | Boss escorts must fire soon after launch, and why the test exists |
| 480–485 | Dashes, ordnance, heavy hulls, twin pairs, the Carrier and boss escorts on cue |
| 486 | The determinism test |

- Known to be missing from every document today: **a new script that spawns ships with brains must seed them and be listed in `SEEDED`, or in `EXEMPT` with a reason** (`test_assault_determinism.gd`). It goes next to the seeds in *The level clock*.
- Also keep: `laser_tender.gd`, `carrier_hangars.gd` and `carrier.gd` name neither `RouteFollower` nor `WaveManager`, because the script cycle leaks; a test that awaits a director wait lets that physics tick finish before it frees the director; every Bomber drop needs its `bay` warning first.

### 4.8 Layouts, layout checks and level 1 (t9)

- Lines: `247-253,260-265,442`. Record: `migration/layouts.md`.
- Home: `docs/architecture/modules/assault.md`, sections *Levels are layouts*, *Level layouts*, *Difficulty variants of a layout*, *Layout lint*, *The timeline dock*, *Levels & director* (route templates and level 1).
- Known to be missing: `assault.md` explains the seeds, but not the instruction: **a new spawn that exists only at one difficulty goes last in its wave**, or the seeds of Normal move. It goes into *Difficulty variants of a layout*.
- Also keep: a moving action hangs on a stop without hold, never on a time cue; an edit of the dock is one undo action with the layout as its context; a `partner` / `target` parameter holds the full compiled name of the other copy; the checks fail on an error at any of the four difficulties.
- Lines 265 and 442 are mostly history: what was converted, which tests were retired and what replaced them. The current part is which rule checks what today. One sentence in 442 is a known gap and must be kept in *Layout lint*: nothing at error level checks that a ship of a timed section is gone before the next `ENEMIES_CLEARED` section ends; L12 only warns.

### 4.9 Encounters, squad messages and the hub (t10)

- Lines: `130,266-271,443-462`. Record: `migration/encounters_hub.md`.

| Lines | Subject | Look here first |
|---|---|---|
| 130 | Heavy Gunship and Carrier in the hub | `open_space.md` §3.3 |
| 266–270 | `EncounterDirector`, placement, lifecycle, leash, cleanup, difficulty | `open_space.md` §3.3 and *Difficulty*; `global.md` → *AnchorIdle* |
| 271 | `SquadComms`, reactions, regroup, reinforcement, idle motion, idle cost, the replay test | `global.md` → *SquadComms*, *AnchorIdle*, *IdleProfile*, *Enemy AI*; the *Squad reactions* sections of the `ENEMY.md` files |
| 443–462 | The hub clearance test and its sweeps A, B and C | `open_space.md` §3.3; `tests/README.md` |

- Line 271 alone has 6,496 characters. Split it by its bold openings.
- Traps to keep findable: `EncounterDirector._tick_cleanup()` is the only removal of an Open Space enemy that is not a death; ships stay flat in `EnemyContainer`; a brain that is handed a channel reads no history; messages are facts, never orders; new hub patrols are appended, so earlier seeds do not move; `patrol_anchor` and `rng_seed` are set before `add_child()`; a jammer belongs in `EnemyContainer`, never in `TacticalSpace`; a new patrol, field, site or jammer in the hub must be added to `test_sector_hub_patrol.gd`; the list of things that were deliberately not built.

### 4.10 Tests (t11)

- Lines: `285-441,463-473,487-520`. Record: `migration/tests.md`.
- Home: `tests/README.md`. It already describes most integrity tests at length, so the main work is comparing. What belongs to one enemy or weapon (487–508: Sniper, Ram Corvette, Bomber, rockets, Missile Corvette, Support Ship, shields) goes to that element's document, near the tests it names.
- Known to be missing: a test that counts random draws must run the Missile Corvette's start-up draws first (`missile_corvette/ENEMY.md`); the script found no mention of `test_module_list_lock.gd`, `test_ship_rotation_single_writer.gd` (by full path), `test_enemy_world.gd`, `test_sprite_edge.gd`, `ROSTER`, or the two sprite scripts with their arguments.
- The numbering ("a third invariant check", "the twenty-first") is dropped; it carries no fact.
- **`PROJECT.md`, the *Testing* bullet** (lines 346–417 at `1142efbe`): move what `tests/README.md` lacks, then replace the bullet by nothing. The sentence under `## Conventions` that t1 wrote gets a link to `tests/README.md`. Record these rows in a second table with `P346-417` in the first column.
- **Correct the texts that say a leak passes the gate.** `/agent/verify.sh` step 3 now fails on leaked objects. These still say or suggest that the gate stays green:

| Place | What to do |
|---|---|
| `tests/README.md`, paragraph on `_wait_for_child_exit_or_timeout()` (near line 384) | correct the sentence |
| `tests/README.md` → *The leak trap has a second half* (near line 1312) | correct the sentence |
| `tests/README.md` → *Checking for leaks* (line 1349) | it begins with the old state and corrects itself in brackets: say the current state first, without brackets |
| comment at the top of `scripts/check-test-leaks.sh` | correct it; the script stays useful as a quick run on its own |
| `tests/unit/test_ship_turn_controller.gd:9-12`, `tests/integration/test_level_1_sequence.gd:14-15` | correct the comment, nothing else |

  `test_level_director_polling.gd:10` tells how it was in the past; it stays. Afterwards search the tests, scripts and living documents for `leak` near `gate` or `GATE PASS` once more.
- `tests/README.md` line 218 cites "the `CLAUDE.md` convention" for configs: link to `docs/standards/gdscript.md#6-data-in-resources`.
- Keep near the top of the README, because every test author needs them: the save-file sandbox, the signal-arity trap, the coroutine leak, GUT time within 240 s, the whole gate output under 1 MiB, and that a bit-identical speed-up proven by a comparison run is allowed.
- Do not shorten or reorganise the rest of the README. That is later work.

## 5. The new harness

### 5.1 Rule files (t12)

Seven files in `.claude/rules/`. A rule reminds and points; it is **not** a second home. Every rule file consists of: the frontmatter, a `#` title, the document to read first (a real link, relative from `.claude/rules/`, so `../../docs/...`), then instructions of one line each with a link where the reason is written. No values, no lists of tests beyond the one that will fail.

Form of the frontmatter, exactly:

```markdown
---
paths:
  - "assault/scenes/enemies/**"
  - "global/enemy_ai/**"
---
```

| File | Patterns | What it holds |
|---|---|---|
| `gdscript.md` | one `"<folder>/**/*.gd"` each for `assault`, `open_space`, `infiltration`, `global`, `boot`, `cutscenes`, `dialog`, `tests`, `addons/assault_layout` | Read the coding standards before writing code. Full typing; signals declared as emitted; never write to a loaded resource; no printing per frame; clocks on `delta`, own seeded randomness; ask by method in `global/`; before a changed signature `tools/codegraph/q callers` |
| `scenes_resources.md` | `"**/*.tscn"`, `"**/*.tres"` | Never `update_project_uids`; never type or copy a UID; no bulk re-save (4.6 rewrites node ids and drops comments in headless saves); the `.tres` wins over the scene; a new layer bit needs a name; a deleted or moved scene means the `game-documentation` skill |
| `tests.md` | `"tests/**"` | Read *House rules* of `tests/README.md`; save-file sandbox; exact arity; free nothing that still waits; hand ticks before real frames; report gate time; the suite pins behaviour, so never change code to make a pinned test read better; hand-ticked rows of one enemy: read its `ENEMY.md` |
| `enemies.md` | `"assault/scenes/enemies/**"`, `"global/enemy_ai/**"`, `"global/boss/**"` | Read the `ENEMY.md` beside the scene; *What a new enemy owes* in `tests/README.md`; one writer of motion; brains tick on physics; a changed behaviour or number goes into the `ENEMY.md`; test fields before `add_child()` go through `privatise_config()`; enemies of an `ENEMIES_CLEARED` section |
| `projectiles_hazards.md` | `"assault/scenes/projectiles/**"`, `"assault/scenes/hazards/**"`, `"assault/scenes/structures/**"`, `"assault/scenes/player/weapons/**"`, `"global/hazards/**"` | One owner per projectile; player bullets through `WeaponBehavior._launch()`; a target that deflects answers `is_armored()` or `deflects_hit()`; hazards are sampled, never write motion; runtime hazards spawn deferred through `spawn_into()`; beams have one clock; the documents `BEAMS.md`, `MINES.md`, `HAZARD.md`, `STRUCTURE.md` |
| `levels.md` | `"assault/layout/**"`, `"assault/scenes/levels/**"`, `"assault/scenes/systems/**"`, `"addons/assault_layout/**"` | Levels are layouts: read *Levels are layouts* in `assault.md`; never instantiate an enemy in `@tool` code; physics clock only; design units; a difficulty-only spawn goes last in its wave; a new spawner seeds and is listed; run `test_layout_lint.gd` |
| `open_space.md` | `"open_space/**"` | Read `open_space.md` §3.3 for encounters; one place removes enemies; ships flat in `EnemyContainer`; the turn controller is the only writer of rotation; the one line that reads the mouse; a new object in the hub needs `test_sector_hub_patrol.gd` |

- The content column is what to say, not finished text. Check each line against the document it links to. If a fact has no home yet, stop and put it there first.
- A brain script loads `gdscript.md` and `enemies.md`: do not repeat one in the other.
- No rule without `paths`: it would load in every session, and such text belongs in `CLAUDE.md`. No rule for documents: the skill covers them.
- In the same task: `docs/standards/documentation.md` section 1 turns `.claude/rules/` into a link; `.claude/skills/game-documentation/SKILL.md` gets one step after "Update the element's own document": *A trap of one area that fails without a message also gets one line in the matching file of `.claude/rules/`, with a link to its home*; the skill's section *Check links* no longer says that dot folders are not read; `tests/README.md` → *The documentation check* describes the new checks.

### 5.2 The automatic check (t12 rules and skills, t13 size of `CLAUDE.md`)

Extend `tests/integration/test_docs_integrity.gd`. Follow its shape: a check is a function that returns messages, so made-up cases prove it can fail.

**t12 adds**

- `HARNESS := ["res://.claude/skills", "res://.claude/rules"]`. `_living_docs(root)` skips dot folders inside `res://`, but works when it is given one of these folders itself. The link test then covers living documents **and** harness files; both parts have their own "found something" assertion: at least 4 `SKILL.md` and at least 7 rules.
- `RULE_LINES := 40`, `RULE_CHARACTERS := 4000`.
- `_rule_messages(path: String, text: String) -> Array[String]`:
  - the first line is `---`, and a later line `---` closes the frontmatter;
  - between them stand `paths:` and then one or more lines `  - "<pattern>"`, nothing else. Quotes are required: `**/*.tscn` without quotes is not valid YAML;
  - the fixed part of a pattern (everything up to the last `/` before the first of `*`, `?`, `[`, `{`) is an existing folder; an empty fixed part is fine; a pattern without any of these signs is an existing file;
  - the whole file is within both limits.
- Read lines with `strip_edges(false, true)`: a checkout on Windows may end lines with `\r\n`.

Why it exists: a rule with broken frontmatter loads in every session, and a pattern for a folder that does not exist never loads. Claude Code reports neither.

**t13 adds**

- `ENTRY := "res://CLAUDE.md"`, `ENTRY_LINES := 200`, `ENTRY_CHARACTERS := 12000`.
- `_entry_messages(text: String) -> Array[String]`, one message per broken limit, for example: `CLAUDE.md: 213 lines, the limit is 200 - move the new text to its home (docs/standards/documentation.md, section 1)`. The message does not mention raising the limit. A line break at the end of the file is not a line.

### 5.3 The new `CLAUDE.md` (t13)

**Test for every line:** would an agent do damage or waste a run if it had not read this before opening its first file? If not, it does not belong here.

The new file is drafted in full in `docs/plans/cmy6kycm3006vo32xi7nityas/claude-md-draft.md` (96 lines, 6,700 characters): what the game is, where to look, the code graph, the three skills, the gate, git, nine traps that give no error, and where new knowledge goes. Copy it; change it only where the finished pages of t1–t12 differ (names of headings, a trap that turned out wrong). It uses real links, so the link check covers it.

**Steps**

1. `git diff 1142efbe -- CLAUDE.md`. Text another epic added meanwhile goes to its home first, with rows in `migration/entry_page.md` that name it (`new` in the first column; the script skips them).
2. Write that record for lines `1-45,530-611`: fates `stays`, `already there` or `moved`. The module table (12–21) is in `PROJECT.md` → *Module map*. A skill may be a home here (`feature-workflow/SKILL.md → Step 2`).
3. `check_migration.py coverage` **without lines** must print `coverage: ok`. If it names a line, its area is not finished: finish it, do not skip it.
4. Take two rows of every other record at random, preferably traps with the fate `already there`, and look the fact up under the heading named. One miss means checking that whole record again.
5. Write the size check of section 5.2 with its test rows and watch it fail on the old file. Only now replace the file.
6. Correct who cites it. Tests, comments only: `test_bullet_pool.gd`, `test_gatling_convergence.gd`, `test_ship_rotation_single_writer.gd`, `test_enemy_contact_damage.gd`, `test_razor_drone.gd`, `test_encounter_lifecycle_brains.gd`, `test_fighter_squad.gd`, `test_gatling_interceptor.gd`, `test_fighter.gd`, `test_swarm_drone.gd` point to `docs/standards/gdscript.md` (or, for the Hijack Pulse row, `hacker_frigate/ENEMY.md`).
7. `docs/architecture/PROJECT.md`: line 4 no longer says `CLAUDE.md` derives from it; the module table says the tests cover every mode, not only the autoloads and `global/`; *Keeping this current* no longer promises to keep `CLAUDE.md` in sync.
8. Afterwards no living document, skill or test may cite `CLAUDE.md` for a rule that is not in it. `docs/enemy-rework/current-enemies.md` and all records stay as they are.

### 5.4 The skills (t2)

`.claude/skills/feature-workflow/SKILL.md`:

- Direct track, before step 3, and Escalated track, stage 4: read `docs/standards/gdscript.md` before writing game code or tests, and the document of the area you change. A small text or value fix does not need it.
- Line 188 keeps pointing to `CLAUDE.md` for the code graph. Line 260 no longer says the documentation skill is "required by `CLAUDE.md`"; it is simply required.

`.claude/skills/feature-workflow/references/epic-prep.md`:

- Research stage: not "Read `CLAUDE.md` and `docs/architecture/PROJECT.md`" (the first is loaded anyway, the second is long). Instead: look up the parts you need in `PROJECT.md`, read `docs/standards/gdscript.md`, then the sections of the module documents that matter.
- Reviewer prompt: "contradicts a convention in `CLAUDE.md`" becomes "contradicts `docs/standards/gdscript.md`", with the same examples.

`.claude/skills/game-documentation/SKILL.md`:

- In the description and under *After a structural change*: a convention is written in `docs/standards/gdscript.md`, no longer in `PROJECT.md` or `CLAUDE.md`. Changing a rule there is a reason to use the skill.
- Step 4 (`PROJECT.md`): only module boundaries, the module map, the autoload set or the shared-systems list. Never a new bullet under *Conventions*.
- Step 8 becomes: touch `CLAUDE.md` **only** when an instruction changes that every session needs before it opens a file (gate, git, a skill, a trap that crosses every area). A new fact, test or phase never goes there; the skill names the home by linking to section 1 of the writing rules.
- Nothing about `.claude/rules/` yet: the task that creates them (t12) adds it.

`.claude/skills/pixel-art-generation/SKILL.md`, lines 194–195: the rule never to pre-multiply by `ArenaCamera.WORLD_SCALE` is cited "per `CLAUDE.md`". Link to `docs/standards/gdscript.md#6-data-in-resources` instead. Nothing else in this skill changes.

Afterwards `grep -rn "CLAUDE.md" .claude/skills` shows only the pointer to the code graph and the rule about when `CLAUDE.md` may change.

Keep the skills' structure and headings. All links are relative to the skill's folder. The three tasks still open in the weapon-loadout epic use these skills, so the text must also be true while the old `CLAUDE.md` is still in place.

### 5.5 Personal files and the size hint (t14)

- `.claude/settings.local.json`: one machine's permissions, 60 entries. Claude Code expects this file not to be committed. The owner was asked to copy it before the next pull.
- `.claude/worktrees/`: three empty folders stored as links to commits (`git ls-files -s` shows mode 160000) with no `.gitmodules`; `git submodule status` fails because of them. Two of the commits do not exist in this repository, the third is part of `main`. Nothing is lost.
- `.gitignore`: add both paths under a comment of their own, *Claude Code: personal settings and worktrees*.
- **Delete them from the working tree:** `rm .claude/settings.local.json`, then `rmdir .claude/worktrees/intelligent-bhaskara-e64592 .claude/worktrees/modest-brahmagupta .claude/worktrees/nervous-kapitsa-78a718 .claude/worktrees` (full names; a command with `cd` and `*` was refused as dangerous). Do not only remove them from the index: the board stages the working tree after you, and a deletion there is certain to be committed. Check with `git status --short`: four lines starting with ` D` and `.gitignore`. Then `git check-ignore --no-index -v .claude/settings.local.json .claude/worktrees/x` names a line of `.gitignore` for both; without `--no-index` it prints nothing, because both paths are still in the index until the board commits.
- `tools/codegraph/claude_hook.py`: the hint that a document is long and should be read in part covers only `docs/architecture/`. `tests/README.md` is larger. Add it to `ARCH_DOCS` and let the text of `DOC_NUDGE` say "this document" instead of "this architecture doc"; update the description at the top of the file and in `tools/codegraph/README.md` (lines 50–52, *PreToolUse*). Check by hand, from the repository root: `echo '{"tool_name":"Read","session_id":"t14","tool_input":{"file_path":"'$PWD'/tests/README.md"}}' | bash tools/codegraph/hook.sh pre` prints the hint, and with `"limit":50` it prints nothing.
- `.claude/settings.json` needs no change.

## 6. Tests and closing

### 6.1 Test rows for rules and skills (t12)

In `tests/integration/test_docs_integrity.gd`:

| Test | Cases |
|---|---|
| Every link in a skill or a rule works | the sweep finds at least 4 skills and 7 rules, more than 40 links, and no message |
| A dead link in a rule fails | `_link_messages("res://.claude/rules/x.md", "[a](../../docs/gone.md)")` gives one message; `../../docs/README.md` gives none |
| Every rule is well formed | all seven files, no message |
| A rule that would load always or never fails | no frontmatter; frontmatter not closed; no `paths`; `paths` without a pattern; a pattern without quotes; an extra key; a pattern for the folder `asault/`; each gives a message |
| Rules that must not fail | `"**/*.tscn"`; two patterns; a pattern naming an existing file; lines ending in `\r\n` |
| The limits | exactly 40 lines pass, 41 fail; exactly 4,000 characters pass, 4,001 fail |

Existing rows stay. `test_records_are_not_checked` still holds: `docs/plans/README.md` is not swept. Added test time stays well under a second.

### 6.2 Test rows for the size of `CLAUDE.md` (t13)

| Test | Cases |
|---|---|
| `CLAUDE.md` is within its limits | the real file, no message |
| A larger one fails | 201 lines: one message that names `documentation.md`; one line of 12,001 characters: one message; both: two |
| The boundary | exactly 200 lines and exactly 12,000 characters pass, with and without a final line break |

The first row fails on the old `CLAUDE.md` (611 lines): see that before replacing the file.

### 6.3 Closing check and report (t15)

This task starts in a fresh session after the rules were committed, so it can see what an ordinary session sees. Write every result into the report.

1. **Loaded at the start.** Save a settings file outside the repository with one hook and run a throwaway session:

```bash
cat > /tmp/loaded.json <<'E'
{"hooks":{"InstructionsLoaded":[{"hooks":[{"type":"command","command":"cat >> /tmp/loaded.jsonl; echo >> /tmp/loaded.jsonl"}]}]}}
E
rm -f /tmp/loaded.jsonl
timeout 60 claude -p "ok" --settings /tmp/loaded.json < /dev/null; grep -o '"file_path":"[^"]*"' /tmp/loaded.jsonl
```

   It answers "Not logged in"; the hook runs anyway (tried on version 2.1.353). The project's `CLAUDE.md` must be listed and **no** file of `.claude/rules/`. One that is listed has broken frontmatter.

2. **Rules load when needed.** With the Read tool open one matching file per rule and check that the rule's text appears: `global/components/overheat_component.gd`, `global/components/bubble_shield.tscn`, `tests/helpers/save_sandbox.gd`, `global/boss/boss_phase.gd`, `global/hazards/` (any script), `assault/layout/lint_issue.gd`, `open_space/systems/encounters/` (any script). If a rule stays silent, fix its patterns and say so; the fix can only be seen in a later session.
3. **Skills are found.** The session's own list shows `feature-workflow`, `game-documentation`, `pixel-art-generation` and `pixellab`.
4. **Nothing was lost.** `check_migration.py coverage` prints `coverage: ok`. Then let an **independent subagent** pick 20 facts from `git show 1142efbe:CLAUDE.md`, at least one from each of the first ten areas of the table in section 3.3 and mostly traps, and find each one starting from the new `CLAUDE.md` in at most two steps (a page, then a heading). Give it the areas table and nothing about the results you expect. Repair every miss and record it.
5. **Sizes.** `CLAUDE.md` in lines and characters before and after; `PROJECT.md`, `assault.md`, `global.md`, `open_space.md` and `tests/README.md` before (at `1142efbe`) and after.
6. **Dossier** in `docs/epics-done/cmy6kycm3006vo32xi7nityas/`: `PRD.md`, `SOURCES.md`, `REPORT.md`, as the `feature-workflow` skill describes. The report links to the migration records, and lists what remains for later phases: the system bullets still in `PROJECT.md`, the length of the module pages, the differences in section 14 of the standards.
7. **For the owner**, in the report and the final message: a proposed text for the board's prompt, for example "`CLAUDE.md` is loaded by itself. Look things up in `docs/architecture/PROJECT.md`; do not read it whole"; and the possible follow-up of typing the last 30 untyped declarations and switching on Godot's warning for them.
8. Append `## Phase 2 - as built (<date>)` to `docs/ideas/cmy68ho4g00wxqs2ygi46oxq3/DECISIONS.md`: what exists, deviations, gaps, growth of the module pages.

## 7. Risks

| Risk | Answer |
|---|---|
| A fact is lost because its names appear elsewhere | Read the place, not the name (3.1); a row for at most 1,000 characters that names an existing heading; the script lists unknown names; random samples before the old file goes and after |
| A rule does not load when it matters | The dangerous traps stay in `CLAUDE.md`; facts stay in documents; the workflow skill names the standards; frontmatter is checked |
| The bulk only moves to the module pages | Merge first; about 4 KB per page is the warning sign; growth is reported |
| The rules grow into a second copy | 40 lines and 4,000 characters, checked |
| The size limit stops a task of another epic | The file is written well below it, and the message says where the text goes |
| Another epic changes the same files | Source is a fixed commit; `CLAUDE.md` is compared before it is replaced |
| The new `CLAUDE.md` makes sessions worse | Watch the first tasks afterwards. `git show 1142efbe:CLAUDE.md` brings back the old one, but the size check must then go too |
| A migration task runs out of time | The record shows which lines are done; the next run continues with the `coverage` output |

## 8. Out of scope

- New element or system documents, and splitting or shortening the module pages and `tests/README.md`.
- The system bullets left in `PROJECT.md` → *Conventions*: the phase about shared systems moves them.
- Refactoring game code to meet the standards, and switching on GDScript warnings.
- Checks for script length, line length or `global/` naming mode code.
- The board's prompt and `/agent/verify.sh`: only the owner can change them.
- Sorting old documents, and the final validation of the whole documentation system.
