# Research: a short CLAUDE.md, scoped rules and code standards

Builds on [`1-context.md`](1-context.md), which holds the audit. This file has the scope check, outside findings, the choices with their
tradeoffs, and what the plan must decide.

## 1. Scope check

Phase 1 changed nothing that this phase planned to do. It left `docs/standards/` ready and only added pointers to `CLAUDE.md`. The scope holds,
with these adjustments:

| Point | Adjustment |
|---|---|
| `CLAUDE.md` is the only file to shrink | `PROJECT.md` has the same problem: 68 KB of conventions, and the board tells every task to read it. The scope moves its general rules out. It must also **not grow** from the migration |
| Godot 4.5 | 4.6.3 is installed and `project.godot` says 4.6. Only a few differences matter here (3.5) |
| Not named in the scope | Five contradictions about the harness itself (context, 8). Fixing them belongs here, because they are in the text being moved |
| Phase 1's writing rules | They name `PROJECT.md` as the home of code conventions. That row changes to `docs/standards/gdscript.md`, as phase 1 planned |
| Loadout epic | Three tasks left. Its plan does not mention `CLAUDE.md`, so nothing in it needs changing. The risk is two epics editing the same files (7) |
| "Verify that Claude Code loads the rules" | I tested how loading works on the installed version (2.2). The final files still need their own check |

## 2. Findings

### 2.1 Outside sources

| Finding | Tradeoff | Values | Source |
|---|---|---|---|
| Keep `CLAUDE.md` to what every session needs. Procedures become skills; rules for one area become rules with `paths`. `@imports` save nothing | Text that loads on demand can fail to load when it is needed | under 200 lines; Claude Code warns from 40,000 characters | [Claude Code: memory](https://code.claude.com/docs/en/memory) |
| `CLAUDE.md` and rules without `paths` are read again after a long session is compacted. Rules with `paths` come back only when a matching file is touched again | What must hold for a whole session cannot live in a scoped rule | | [Claude Code: context window](https://code.claude.com/docs/en/context-window) |
| `CLAUDE.md` is guidance, not enforcement. What must always happen needs a hook or, here, a test | Every enforced rule costs gate time or an annoying failure | | [Claude Code: memory](https://code.claude.com/docs/en/memory) |
| Agents follow the instructions in such files well, but **overviews of the repository did not help them**. The files did not generally raise success, and raised cost by over 20 % | The same study found that **file length had no significant effect**, so a shorter file saves cost but may not improve results. Its files averaged 641 words, far smaller than ours | | [Gloaguen et al., *Evaluating AGENTS.md*](https://arxiv.org/abs/2602.11988) (2026; read in part) |
| Scenes should have no outside dependencies; where they must, a parent passes them in. Signals answer to things that happened and are named in the past tense | More wiring in the parent | | [Godot 4.6: scene organization](https://docs.godotengine.org/en/4.6/tutorials/best_practices/scene_organization.html) |
| Use an autoload only for a system that manages its own data and is needed everywhere | Shared state makes the source of a bug hard to find | | [Godot 4.6: autoloads versus regular nodes](https://docs.godotengine.org/en/4.6/tutorials/best_practices/autoloads_versus_regular_nodes.html) |
| Typed GDScript finds errors earlier and runs faster. `as` turns a wrong type into `null` silently; a typed variable fails at once | A few more words per line | lines under 100 characters | [Static typing](https://docs.godotengine.org/en/4.6/tutorials/scripting/gdscript/static_typing.html), [style guide](https://docs.godotengine.org/en/4.6/tutorials/scripting/gdscript/gdscript_styleguide.html) |

**Judgement call.** I found no source with a proven size limit for a script. The limits in 3.5 come from this project's own numbers.

### 2.2 Tested here: when a scoped rule loads

Claude Code 2.1.353, in the kind of session the board starts, with temporary rules in a subfolder:

| Action on a matching file | Rule loaded |
|---|---|
| Read tool | yes |
| Write tool, creating a new file | yes |
| `cat` of one file | yes |
| a list of several patterns, and `**/*.{tscn,tres}` | yes |
| `cat file \| head` together with another command | **no** |
| `sed -i` | **no** |

A separate `claude -p` is not logged in here, but it still ran an `InstructionsLoaded` hook. That lists the files loaded **at session start**
without needing a model answer. Bug reports describe scoped rules that never load and give no error
([33581](https://claudeissues.com/issue/33581-bug-path-scoped-rules-with-multiple-paths-in-frontmatter-silently-fail-to-load); I read it only in search
results). I could not reproduce that one, but silent failure is the real danger.

**What this means:**

- An agent that uses only the code graph, a search over many files, the Godot MCP or `sed` never sees the scoped rule.
- So a rule file is a **reminder and a pointer**. Each fact also needs a home that a person or agent can find without it.
- Not tested: whether a rule added to the *project's own* `.claude/rules/` loads in a session that is already running. Check it in a later task
  than the one that creates the rules.

## 3. Choices and recommendations

### 3.1 What stays in `CLAUDE.md`

**Test for each line:** *would an agent do damage, or waste a run, if it had not read this before opening its first file?* If not, it moves.

| Stays | Because |
|---|---|
| What the game is (three sentences), engine version, links to `PROJECT.md`, the game reference and `docs/README.md` | Orientation |
| Code graph: when to use it, two or three commands, never `graphify update` | Applies before any file is opened |
| Test command, `/agent/verify.sh`, "read `tests/README.md` before writing a test" | Every implementation task |
| Git: branch, never `main`, who commits and pushes | Damage cannot be undone |
| UIDs: never `update_project_uids`, never type or copy one | Fails silently |
| Art, workflow, documentation: one or two lines each, naming the skill | A skill helps only if it is started |
| The few code rules that fail silently and cross every area (list below) | Broken before any rule file loads |
| Where things live: one short table | Replaces most of the file |

**Code rules to keep, one line each with a link:** configs are shared, never write to a loaded one; every projectile has one owner; one writer
of motion; coordinates in design units; declare a signal as it is emitted; the code is the truth, record contradictions.

| Size option | For | Against |
|---|---|---|
| Only the official limit: 200 lines | Matches Claude Code's guidance | A line can hold 6,500 characters today, so a line count alone guards nothing |
| **At most 200 lines and 12,000 characters, written at about 120 lines (recommended)** | Room to grow without a failed gate; about a tenth of today | Two numbers |
| 60 lines, links only | Cheapest | Drops the traps that no file read brings up |

The module table can go to `PROJECT.md`, where the same table already is. The study above suggests that overviews are the least useful part.

### 3.2 Where the rest goes

| Option | For | Against |
|---|---|---|
| A. All detail into scoped rules | Loads by itself | 100 KB of a second description of the game, beside the documents |
| B. All detail into documents, no rules | One home per fact | Nothing reminds an agent that opens `carrier_brain.gd` |
| **C. Facts into documents; short scoped rules that point there (recommended)** | One home per fact, and a reminder at the right moment | Two places to keep correct; the reminder must stay short |
| D. `CLAUDE.md` files in subfolders | Load like rules | Cannot cover file types or several folders at once; more files with the same name |

By kind of fact, following the homes phase 1 fixed:

| Kind | Home |
|---|---|
| One enemy, boss, hazard or structure, and the traps of its tests | its own document |
| Layouts, routes, waves, projectiles | `assault.md` |
| Encounters, hub placement | `open_space.md` |
| Shared components, enemy AI, boss machinery, difficulty | `global.md` |
| Tests and gates that cover many things | `tests/README.md` |
| General code rules | `docs/standards/gdscript.md` |
| History: phase numbers, "the plan expected", retired gates, one-time measurements | the finished epic's dossier. Drop it if the dossier has it; if not, add it to the migration record, because finished dossiers are records |

`PROJECT.md` is not a destination.

### 3.3 The migration record

- One table row per paragraph of the old file (about 110): old line, first words, new home, and `moved`, `merged`, `already there`, `history` or `wrong`.
- `already there` needs the heading where the reader finds it. A matching name is not proof (context, 2.1).
- Where: this epic's plan directory. It is history, so it is a record and not a living document. The final report links to it.
- The old text stays in git at `1142efbe`. The plan should name the commit that is really used as the source.
- **Move first, delete last.** Each task copies one area to its homes and records it. Only the last migration task replaces `CLAUDE.md`. Until
  then nothing can be lost, and an interrupted run leaves the harness working.
- That last task must first compare `CLAUDE.md` with the source commit, in case another epic added text meanwhile.

### 3.4 The rule files

Proposed, each at most 40 lines:

| File | `paths` | Holds |
|---|---|---|
| `gdscript.md` | every `.gd` in the game folders and `tests/`, not `addons/` | The rules most often needed; link to the standards |
| `scenes_resources.md` | `**/*.tscn`, `**/*.tres` | UIDs, configs, collision layer names, no mass re-save |
| `tests.md` | `tests/**` | Read `tests/README.md`; leaks, time and output limits, hand-ticking traps |
| `enemies.md` | `assault/scenes/enemies/**`, `global/enemy_ai/**`, `global/boss/**` | Read the `ENEMY.md` first; what a new enemy owes; one writer of motion |
| `projectiles_hazards.md` | projectile, hazard and structure folders, `global/hazards/**` | One owner; who hurts whom; hazards never write motion |
| `levels.md` | `assault/layout/**`, `assault/scenes/levels/**`, `assault/scenes/systems/**` | Layouts, physics clock, seeds, lint |
| `open_space.md` | `open_space/**` | Encounters, one place that removes enemies, turn controller |

- No rule without `paths`: it would load in every session and belongs in `CLAUDE.md`.
- No rule for documents. The skill covers them.
- A brain script loads two of these files. At 40 lines each that is still small.

### 3.5 The coding standards

**One page, `docs/standards/gdscript.md`, for people and agents.** Aim for under 250 lines. Same style as the writing rules: a rule, a short reason, a
project example, the gate that checks it if there is one. It links to `global.md` for recipes.

| Section | Main content | Already in the project |
|---|---|---|
| Version | 4.6; differences from 4.5 | yes |
| Scene and folder organisation | by game mode; a scene works alone; the parent passes dependencies in | yes, unwritten |
| Composition | small components, inheritance for a true family only | yes |
| Responsibilities and size | brain requests, mover moves, root wires; when to split | partly |
| Signals | arity, past tense, `EventBus` only across systems, connect by reference | yes |
| Data | `Resource` configs, private and flat copies, coordinates | yes |
| State and time | state nodes, brains, phases; physics clock; waits that can be abandoned; seeded randomness | yes |
| Naming and formatting | Godot's guide; exceptions | mostly |
| Types | full typing, typed collections, `as` against a typed variable | yes |
| Performance | measure first; pools; no per-frame printing | partly |
| Coupling | `global/` does not use mode code; ask by method, not by class; one writer | partly |
| Logic, presentation, UI | UI listens and sends requests, and holds no game rules | partly |
| Overengineering | no base class, signal or setting without a second user | unwritten |
| Where the code differs | the table below | new |

**Differences from Godot 4.5 worth stating:**

- Scenes saved in 4.6 gain a unique id per node. Only 36 of the 201 scenes have them, so saving an old scene in the editor changes many lines.
  Do not mass-upgrade scenes as a side effect.
- `duplicate(true)` no longer copies resources from other files. That change came with 4.5; `duplicate_deep()` is the explicit form. The project's flat
  configs avoid the problem.
- The rest of the [4.6 upgrade page](https://docs.godotengine.org/en/4.6/tutorials/migrating/upgrading_to_godot_4.6.html) is mostly about 3D, C#, glow and
  Android. Glow defaults changed too. Only `bullet.tscn` and `sniper_bullet.tscn` hold a `WorldEnvironment`, and neither switches glow on (`glow_enabled` is not set).

**Where existing code differs.** The standards say so and set the rule for new code only:

| Rule | Today |
|---|---|
| Lines up to 100 characters | 1,162 lines are longer |
| Split a script before 500 lines | 30 are longer, mostly enemy brains; the largest has 2,360 |
| `global/` does not name mode code | 20 scripts do, among them `boss_reinforcements.gd`, `player_menu.gd` and `emp_blast_module.gd` |
| File name matches the class | 21 do not |
| Typed `Dictionary` and `Array` | many plain ones |
| Comments explain why, without project history | about 600 mentions of a phase |

The size number should be a **signal to stop and think, not a gate**. Splitting `fighter_brain.gd` is a separate refactoring for the owner to decide.

**Turning on Godot's "untyped declaration" warning** would enforce typing. About 30 places would need a type first, and
`test_project_load_integrity.gd` fails on any logged warning. It changes game code, so it is a follow-up, not part of this phase.

### 3.6 The check

Extend `test_docs_integrity.gd`. Everything else about the harness stays untestable by the gate.

| Check | Why |
|---|---|
| Links in `.claude/skills/` and `.claude/rules/` | In scope. I ran the existing functions over the skills: 7 files, 45 links, none broken, 11 ms. The folder must be named explicitly, because Godot's directory listing skips dot folders |
| `CLAUDE.md` within the line and character limits | In scope |
| Each rule starts with valid `paths` frontmatter, and each pattern's folder exists | A typing error makes a rule load always, or never, **without any message** |
| Each rule within its line limit | Rules would otherwise become the new `CLAUDE.md` |

- The size message must say where to put the text instead, and must not suggest raising the limit.
- `CLAUDE.md` should use real links, not paths in backticks, so the link check covers it.

### 3.7 Skills, settings and other files

- **`game-documentation`:** step 8 becomes: touch `CLAUDE.md` only when an instruction that every session needs changes. A new fact goes to its
  home. A new trap for one area goes to its document, plus one line in the rule file if it fails silently.
- **`feature-workflow`:** implementation tracks read the standards before writing code. The reviewer prompt checks conventions against the standards.
  Preparation runs read the needed parts of `PROJECT.md`, not all of it.
- **Hook:** make the size warning also cover `tests/README.md`. Optional.
- **Personal files:** ignore `settings.local.json` and stop tracking it; delete the three `worktrees` entries and ignore the folder.
  **Pulling that commit deletes the file on the owner's computer**, so they should copy it first. It stays in the git history; I saw no passwords or keys in it.
- **Board prompt:** suggest that the owner changes "read `CLAUDE.md` and `PROJECT.md` first". Claude Code already loads the first by itself, and the second is
  79 KB per task.

## 4. What must not happen

- No text leaves `CLAUDE.md` before its row in the migration record names a home.
- No fact is copied into a document without checking that it is still true there. Contradictions go to `docs/discrepancies.md`.
- No rule invented for the standards. Each is an existing convention, Godot's guidance, or marked as new for the owner to accept.
- No game code changes. Comments in tests that cite `CLAUDE.md` are the only `.gd` edits, besides the check itself.

## 5. Order of work

The plan may cut this differently.

1. The coding standards, with the general rules moved out of `PROJECT.md`. Other tasks link to them.
2. Move the knowledge by area, one task each: heavy ships and bosses; hazards, mines, beams, structures and jamming; layouts and routes; encounters and squads;
   tests. Each fills its part of the migration record.
3. The rule files, which can now link to finished homes.
4. The new `CLAUDE.md`, replacing the old one, and corrected citations in tests, skills and documents.
5. The check: links, sizes and frontmatter, with failing examples.
6. Personal files, then the loading test in a fresh session, and the final report.

Step 2 is the most work and the most risk. Tasks 2a–2e edit `assault.md` and `global.md`, so they should run one after another.

## 6. Dependencies

| Who | What they take from this phase |
|---|---|
| Loadout tasks t3–t5 | the skill's new rule for `CLAUDE.md`; the standards for new code |
| Later phases: shared systems, then element documents | the migration record, which shows where each fact went; the 26 system bullets left in `PROJECT.md` |
| Final validation | the extended check |

## 7. Risks and edge cases

| Risk | Answer |
|---|---|
| A fact is lost because its names appear elsewhere | Record per paragraph, with a heading. The plan review and the last task check a sample against the source commit |
| A scoped rule does not load when it matters | Silent traps stay in `CLAUDE.md`; facts stay in documents; the workflow skill names the standards |
| The rules become a second copy of the documents | 40-line limit in the check; a rule gives an instruction and a link, no values |
| The bulk moves to `assault.md` and `global.md`, already 170–190 KB | Most is there already, so merge. Splitting those files belongs to a later phase; the plan should report their growth |
| The loadout epic edits the same files | Work from the files as they are that day; compare `CLAUDE.md` with the source commit before replacing it |
| Element documents fail their own gate after text is added | Run `test_enemy_docs.gd` after each move; no deleted names |
| The size limit blocks an unrelated task | Written well below the limit; the message says where the text goes |
| Moving a heading breaks links | Keep `## Conventions` in `PROJECT.md`; the link check catches the rest |
| The first session with the new `CLAUDE.md` behaves worse | Watch the first loadout task afterwards; git can restore the file in one step |
| Removing the `worktrees` entries | Nothing is lost: two of the three commits are not in this repository, and the third is part of `main` and `agent/auto-dev` |

## 8. Testing requirements

- **Each new check has a failing example:** a broken link in a rule; 201 lines; one line over the character limit; missing or unclosed frontmatter; a pattern
  for a folder that does not exist. Exactly 200 lines must pass.
- **The sweep must find files:** at least one rule and four skills, or an empty folder would pass.
- **Stay green:** `test_docs_integrity.gd`, `test_enemy_docs.gd`, `test_suite_integrity.gd` and the full gate. Added gate time should be well under a second.
- **By hand, written into the task report:**
  - files loaded at session start, listed with an `InstructionsLoaded` hook;
  - one matching file read per rule in a fresh session, and the rule text seen;
  - a sample of 20 old paragraphs, each found from the new `CLAUDE.md` in two steps or fewer.
- **Not testable:** whether agents follow the shorter file better.

## 9. Questions for the plan and the owner

| # | Question | Suggested default |
|---|---|---|
| 1 | How large may `CLAUDE.md` be? | 200 lines and 12,000 characters, checked by the gate; written at about 120 lines |
| 2 | Facts in documents with short rules that point there, or full text in the rules? | Documents plus short rules (3.2) |
| 3 | Line length: Godot's 100, or the 120–130 much of the code uses? | 100 for new code, not checked |
| 4 | Should a script over 500 lines be a warning in the standards or a failing check? | A written signal only |
| 5 | May the 26 system bullets stay in `PROJECT.md` until the shared-systems phase? | Yes, but they may not grow |
| 6 | Stop tracking `settings.local.json`, which deletes it on the owner's computer at the next pull? | Yes, after the owner has copied it |
| 7 | Who pushes after a board run? `CLAUDE.md` and the board's prompt disagree | Write "the harness commits and pushes; you do neither" |
| 8 | Will the owner shorten the "read first" line in the board's prompt? | Yes: name `PROJECT.md` as a page to look things up in |
| 9 | Fix the ~30 untyped places and turn on the warning later? | A separate task, after this phase |
