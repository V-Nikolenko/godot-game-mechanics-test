# Research: documentation foundation

Builds on [`1-context.md`](1-context.md), which holds the audit. This file has the scope check, outside findings, the choices with their
tradeoffs, and what the plan needs to decide.

## 1. Scope check

This is the first phase, so nothing earlier has changed it. Four facts affect the scope:

- **The project is on Godot 4.6, not 4.5.** The later code-standards phase should be written for 4.6.
- **A documentation system already exists** (June 2026: hub, module docs, a document beside each entity, a skill). This phase repairs
  and completes it; it does not start one.
- **The weapon-loadout epic is running** and will edit weapon docs, `global.md` and `CLAUDE.md` while this phase is built.
- **The audit is done here.** The plan can use section 5 of the context file as the first content of the discrepancy record. It is broad,
  not exhaustive: enemy documents were only scanned for dead names, and the module docs were checked in part.

## 2. Outside findings

| Finding | Tradeoff | What it suggests here | Source |
|---|---|---|---|
| Important docs belong in source control, ideally with the code they document. Each fact needs one *canonical* page, each page one purpose | Beside the code, docs are harder to browse, so an index page becomes necessary | Keep element docs beside their scenes and add the index | [Software Engineering at Google, ch. 10](https://abseil.io/resources/swe-book/html/ch10.html) |
| A landing page only routes readers. One that does more is "not doing its job" | Someone reading only the index gets very little | One sentence, a status and a link per row; no numbers | same chapter |
| Reference text should describe and only describe, use standard patterns, and mirror the structure of the product | Reasons need a home of their own, or they get lost | Same section order per category; separate design from implementation; put history in the epic dossiers | [Diátaxis, Reference](https://www.diataxis.fr/reference/) |
| Long design documents go unread; the first page is what people read | One page cannot hold a boss | Every template opens with a short summary that stands alone | Stone Librande, [One-Page Designs](https://gdcvault.com/play/1012785/One-Page) (GDC 2010; **read only through search summaries**, the talk was not watched) |
| An easy-to-edit wiki did not fix staleness: "people still have to do it, and so it still doesn't get done" | Enforcement costs gate time and annoys when wrong | Check mechanically what can be checked; the skill handles the rest | [Game Developer, *Collaborating with Wiki*](https://gamedeveloper.com/production/manager-in-a-strange-land-collaborating-with-wiki) (2003) |
| Status labels lag too: Python PEPs were still marked "Accepted" after their features had shipped | More labels means more to keep true | Four labels, each with a test a reader can apply against the code | [discuss.python.org, PEP status](https://discuss.python.org/t/multiple-released-peps-have-status-accepted-not-final/20776) (search summary) |
| `CLAUDE.md` should stay under 200 lines. Procedures belong in skills, area-specific rules in `.claude/rules/` with `paths`. `@imports` do not save context | A rule or skill that does not load is as good as missing | Standards live in `docs/`; the skill points to them; `CLAUDE.md` gets a pointer | [Claude Code: memory](https://code.claude.com/docs/en/memory) |
| A `SKILL.md` stays under 500 lines, with details in supporting files read on demand. The description is cut at 1,536 characters | Supporting files are read only if the skill says when | Short `SKILL.md` with one workflow per ability; templates in separate files | [Claude Code: skills](https://code.claude.com/docs/en/skills) |

**Judgement call.** I found no source on tracking feature status in game documentation. The labels in 3.4 come from the idea and from
the cases found in the audit.

## 3. Choices and recommendations

### 3.1 Where element documents live

| Option | For | Against |
|---|---|---|
| A. All under `docs/` | One tree to browse; the most literal reading of "a dedicated `docs` directory" | Breaks the enemy gate, 15 scripts, 38 living docs, and paths in over 220 records. The document is no longer next to the scene being edited |
| B. All beside the code | No moves | Weapons are a `.tres` in a shared folder; systems span folders. They have no folder of their own |
| **C. One rule for both (recommended)** | Nothing breaks, every element has exactly one possible place, and the index hides the difference | Two locations; the rule must be written down |
| D. Under `docs/`, with stubs beside scenes | Looks complete from both sides | Two files per element, one always stale. The project already has two such stubs |

**The rule for C:** *if the element has its own scene folder, its document is in that folder. Otherwise it is
`docs/game/<category>/<id>.md`.* A file under `docs/game/` is named after the id the code uses (`sniper_shot`, `plasma_nova`), so a missing
file can be found by a script. Beside-scene names stay as they are: `ENEMY.md` (bosses too), `HAZARD.md`, `STRUCTURE.md`, `RACER.md`.

This is the owner's choice, because the idea can be read as asking for A. The later migration phase depends on it.

### 3.2 Target structure

New items are marked `+`. Nothing else moves in this phase.

```
docs/
├── README.md                    + map of docs/: what is current, what is a record
├── game-reference.md            + the global index (the entry point for game content)
├── discrepancies.md             + documents against code, seeded from the audit
├── standards/
│   ├── documentation.md         + the writing rules
│   └── templates/               + one per category
├── game/                        + elements without a scene folder; a folder appears with its first document
│   ├── weapons/  upgrades/  pickups/  systems/
├── architecture/                  how the code is built (unchanged)
├── enemy-roster.md, game-structure.md, scoring_guide.md …   unchanged
└── plans/  epics-done/  ideas/  superpowers/  enemy-rework/  race-improvements/     records
```

- **Shared concepts have one home.** Rules of play go in `docs/game/systems/`, shared code in `docs/architecture/modules/global.md`,
  project-wide conventions in `PROJECT.md`, and tests in `tests/README.md`. An element document links to the concept and states only its own
  values and exceptions.
- **`PROJECT.md` stays the code hub, and the game reference is the content hub.** They link to each other.
- **Records stay put.** `plans`, `epics-done` and `ideas` are the board's paths. Moving the old plans to an archive is a job for the
  migration phase; until then `docs/README.md` says they are history.
- **Later phases** can add `docs/standards/gdscript.md` and `.claude/rules/` without changing this layout.

### 3.3 The game reference

One table per category with four columns: **Name** (with the code id), **What it is** (one sentence), **Status**, **Document**.

- Estimated 120–130 rows and about 20 KB: 81 elements come from lists in the code, the rest are systems, enemy weapon families, missions, track
  pieces and single items.
- **Document** links to the best current text, which may be a section (`assault.md#player-ship`). With none it reads exactly
  `not documented yet`, so gaps can be counted. By the audit those are at least the five main weapons, the ally fighter and the race
  track's obstacle. A section that exists but is thin is linked and marked `(section)`.
- Enemy rows link to `ENEMY.md` and the page points once to *Roster at a glance*. Verbs, ranges and sizes are not repeated.
- No numbers in the sentences: copied numbers are what went stale (context, 5.3).

A generated index was considered. It cannot drift, but the sentences and the status need a person, and the project would gain a build
step. A hand-written page with a completeness check gives the same protection.

### 3.4 Status and uncertainty

| Label | Test |
|---|---|
| **Implemented** | It runs in the game's code |
| **Experimental** | It runs, but the owner treats it as a trial or prototype |
| **Designed, not implemented** | An approved plan or design exists; the code does not, or only partly |
| **Proposed** | Only an idea |

- A short note covers what the label does not: *placed nowhere*, *unreachable*, *partly built*, *placeholder*. The audit found cases
  of all four, and a fifth label for them would blur the first.
- **"Not play-tested" is not a status.** It applies to nearly the whole reworked roster. State it once per document under *Known gaps*.
- **Undecided questions** use one fixed marker, `> **Undecided:** …`, so they can be searched for. A statement without a marker means "true
  in the code today".
- **Proposals never sit among facts.** They go in a separate section at the end of the document.
- Infiltration as *Experimental* follows from "early prototype" in `game-structure.md`. The race sub-mode is *Implemented, unreachable*. The
  owner should confirm both.

### 3.5 Design and implementation in one document

Recommended: one file, two parts in a fixed order. *Design* says what the player meets, without class or file names. *Implementation* says
which scenes, scripts, settings and tests make it. The alternative, two files per element, doubles the files and separates facts that change
together. A large system may still split, as scoring does today.

Values are written once, in a single table, with the name of the setting they come from. Prose refers to the setting by name.

### 3.6 Templates

| Template | Own sections beyond the common ones | Based on |
|---|---|---|
| Common head | Title with role; status; two-sentence summary; links to parent concepts | new |
| Enemy | Stats, behaviour, telegraphs, Assault route actions, encounter use, difficulty, design checklist, known gaps, files, tests | the 25 `ENEMY.md` files; **must keep the gate's exact headings** |
| Boss | Enemy, plus parts, phase ladder, escorts, death | `space_fortress`, `dreadnought`, `carrier` |
| Structure or hazard | Who it affects, field or contact rules, telegraph, lifetime, placement | the 11 `HAZARD.md` and 2 `STRUCTURE.md` files |
| Weapon | Firing pattern, values, heat, what stops it, how it is unlocked | none today |
| Pickup or item | Effect, one-time or respawning, where it is found, message | table in `global.md` |
| Upgrade | Slot, passive or active, effect, cost or cooldown, differences per mode, how it is unlocked | `SHIP_MODULES.md` |
| Gameplay system | Rules of play, states, interactions, what is saved, who uses it | `scoring_guide.md` and its internals page |

Sections that do not apply are left out, not filled with "none". Racers keep their present format; a racer template can come with migration.

### 3.7 The skill

| Option | For | Against |
|---|---|---|
| Extend `updating-project-docs` | No references to change | Its name says "update"; it now also has to create, audit and index |
| **Replace it with `game-documentation` (recommended)** | Name and description match the six abilities; one skill | Change four references. The running loadout plan names the old skill |
| Two skills | Each is small | They would compete, which the scope forbids |

- Keep every trigger of the old skill in the new description, and carry over its checklist steps.
- `SKILL.md` holds one short workflow per ability. The rules stay in `docs/standards/documentation.md` and are linked, so they
  exist once. Templates stay under `docs/standards/templates/` for people and the skill alike.
- Drop what the audit proved wrong: `EnemyPathMover`, copying the Fang file, "never commit".
- "Find outdated documents" cannot rely on file dates (context, 5.3). It should list the settings and names a document cites and compare
  them with the code, using `tools/codegraph/q`.
- **For the loadout epic:** its remaining tasks read `CLAUDE.md`, which will name the new skill, but their plan says the old name. Either
  leave the old folder until that epic closes, containing one line that points to the new skill, or change that one line in its plan.
  I recommend changing the line, so there is never a second skill.

### 3.8 The integrity check

| Option | For | Against |
|---|---|---|
| **A GUT test, `tests/integration/test_docs_integrity.gd` (recommended)** | The only kind of check the gate enforces. Works on every machine with Godot. Follows `test_enemy_docs.gd` | A mistake in a document can now fail an unrelated task |
| Script in Python or shell | Fast to run alone | Not in the gate, which cannot be changed here |
| Existing link checker | Handles odd Markdown | A new dependency, not installed, and still outside the gate |

I measured a prototype in GDScript over all 75 living docs: **22 ms** for 346 links with heading anchors. It found the same two broken links as
a separate Python version, and no false alarms. Gate time is not a concern.

What it should check:

1. Every relative link and heading anchor in the files it covers.
2. Every id from the code has exactly one row in the reference: enemies, hazards, structures and racers from their directories; main weapons,
   sub-weapons and ship modules from their lists; pickups from their scenes.
3. No row names an id that is gone.
4. Every row has one known status, and either a working link or exactly `not documented yet`.
5. Each new template and the skill link to files that exist.

It should **not** sweep gameplay systems: no list of them exists in the code, so any sweep (for example over autoloads) would fail the loadout
epic for reasons its agent cannot see.

**Which files does check 1 cover?** The scope says "what this phase creates". Only two links are broken in all living docs, so covering all
of them costs two one-character fixes and protects the documents the index points to. I recommend that. Records stay out: they have 22
dead links that are part of history.

### 3.9 Documents to convert as proof

- **`assault/scenes/hazards/big_asteroid/HAZARD.md`**: short, beside its scene, one known error. Proves the hazard template.
- **`docs/scoring_guide.md`** with its internals page: five known errors. Proves the system template and the design/implementation split.

Not recommended: an enemy document (its gate already fixes the format) or `SHIP_MODULES.md` (15 elements at once). A new weapon document would be
useful, but writing missing element documents belongs to a later phase.

### 3.10 The discrepancy record

Recommended: a new `docs/discrepancies.md`, a table with *where, the document says, the code does, which side is believed right,
state*. `docs/discovered-bugs.md` is a closed log with other rules, so reusing it would mix the two.

- Rows leave the table when resolved; git keeps the history.
- In this phase, fix a document only where it is converted or its link is broken. The rest are recorded, as section 6 of the idea asks.
- The six "undecided" rows go to the owner, because either side may be right. They are not changed here.

## 4. What must not happen

- No text is deleted without a new home named in the same change.
- No statement enters the index or a template without being read in the code. The audit shows existing documents are not a safe source for
  racers, scoring, pooling and ship modules.
- `CLAUDE.md` gets a pointer to the reference and standards, the new skill name in its *keep the docs current* section, and nothing else.

## 5. Order of work

The plan may cut this differently:

1. Standards, templates and `docs/README.md`: everything else follows them.
2. The discrepancy record.
3. The game reference. It is the largest piece; it can be split into enemies, hazards, structures and racers first, then weapons, upgrades, pickups,
   missions and systems.
4. The integrity test. It needs the finished index, and the two link fixes.
5. The skill, and the change of references to it.
6. The two converted documents.
7. Pointers in `CLAUDE.md` and `PROJECT.md`, and a repair of the two stale index pages (`docs/plans/README.md`, `docs/epics-done/README.md`).

## 6. Dependencies on later phases

| Later phase | What it takes from this one |
|---|---|
| Writing and migrating element docs | the location rule, templates, `not documented yet` rows as the work list, the discrepancy record |
| Smaller `CLAUDE.md` | the shared-concept rule (where each fact goes), `docs/standards/` |
| Code standards | `docs/standards/gdscript.md`; Godot 4.6 as the version |
| Final validation | the integrity test, extended to more checks |

## 7. Risks and edge cases

| Risk | Answer |
|---|---|
| The index is wrong on day one because it was written from old documents | Write each row from the code; the review spot-checks rows against their source files |
| The loadout epic changes weapons while this is built | Read the catalogues at the time of writing. The check reads the code's lists, so it fails if a new id has no row |
| Another epic's agent adds an enemy and the gate fails | Intended. The failure message must say which row to add and in which file |
| Labels go stale | Few labels; the check covers presence, not truth. State that limit in the test, as `test_enemy_docs.gd` does |
| Standards get longer than anyone reads | Aim for one page of rules plus templates; no history or reasoning in them |
| The new skill is not picked up | The description keeps the old triggers; `CLAUDE.md` and `feature-workflow` name it |
| The checker misreads Markdown | Test cases for: code fences, inline code, links to folders, external links, images, titles after the address, duplicate headings (`-1` suffix), headings with punctuation or code, a pipe inside a table cell |
| A Windows checkout hides a wrong-case link | The gate runs on Linux, where the case must match |

## 8. Testing requirements

- **New test:** the five checks in 3.8, plus one made-up failing case per check (the project's rule: prove a gate can fail).
- **Minimum counts**, so an empty sweep cannot pass: more than 20 enemies, 5 main weapons, 15 modules.
- **Stay green:** `test_enemy_docs.gd` unchanged, `test_suite_integrity.gd`, and the full gate.
- **Gate budget:** well under a second, and no output when green.
- **Not testable, needs a reader:** whether a sentence is true, whether a status is right, and whether the standards are clear.
- **For the skill:** try it on one real case per ability (create, update, find a gap, repair an index row, check links, separate a proposal from
  a decision) and write down the results in the task report.

## 9. Questions for the plan and the owner

| # | Question | Suggested default |
|---|---|---|
| 1 | Do element documents stay beside their scenes, or does everything move under `docs/`? | Stay; the rest goes to `docs/game/` (3.1) |
| 2 | Replace the old skill, or extend it under its old name? | Replace with `game-documentation` (3.7) |
| 3 | Should the link check cover all living documents or only new ones? | All living documents (3.8) |
| 4 | Infiltration *Experimental*, the race *Implemented, unreachable*? | Yes |
| 5 | Racers have 10 shield charges in the game and 1–2 in their documents. Which is intended? | Record as undecided |
| 6 | Should the six possible game bugs in the context file (5.2) become tasks on the board? | Record only; the owner decides |
| 7 | Godot 4.6 as the version for the later code standards? | Yes, since the project already runs on it |
