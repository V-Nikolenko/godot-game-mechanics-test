---
name: game-documentation
description: Use after any structural change to the game's scenes or scripts (adding, renaming, moving or deleting an entity, shared component, ship module, autoload, module or mechanic, reworking a mechanic, moving a module's boundary, or changing a code rule in docs/standards/gdscript.md), and for any work on game documentation - writing or updating a game document, looking for missing or outdated documentation, changing docs/game-reference.md, checking documentation links, or recording an undecided or proposed mechanic.
---

# Game documentation

**Open [the writing rules](../../../docs/standards/documentation.md) first.** They say where a page goes, its shape,
the status labels, the markers and the index columns. This page holds only the steps. Make a to-do item for each step
that applies.

| You are | Follow |
|---|---|
| finishing a change to scenes or scripts | [After a structural change](#after-a-structural-change) |
| writing a new document | [Create a document](#create-a-document) |
| changing an existing one | [Update a document](#update-a-document) |
| looking for gaps or stale text | [Find missing or outdated documents](#find-missing-or-outdated-documents) |
| changing the game reference | [Keep the index](#keep-the-index) |
| checking links | [Check links](#check-links) |
| unsure whether something is real | [Separate decisions from proposals](#separate-decisions-from-proposals) |

## After a structural change

Do this before finishing a task that:

- added, renamed, moved or deleted an **entity** (a racer, an enemy, a hazard), a **shared component**
  (`global/components/`), a **ship module** (`global/ship_modules/`) or an **autoload**;
- added or removed a **module** or top-level directory, or changed a module's boundaries;
- added, reworked or removed a **mechanic** (waves, scoring, a player state, the race, mission select, …);
- changed a **convention**: a rule of [the coding standards](../../../docs/standards/gdscript.md) (coordinates, config
  pattern, engine version, …). A convention is written only there.

**Pure tuning** (a changed default or value) needs a document change only where a document names that value: search
the documents for the setting's name and the old value.

1. **Classify** the change: entity, component, module, mechanic or convention.
2. **Find the documents.** `tools/codegraph/q affected <Class>` lists the files that depend on what you changed. Their
   modules are the documents to check. Search those documents for the class name and edit the sections you find; do
   not read a 100 KB document end to end. The graph knows only the code as it is now, so for a renamed or deleted
   thing also search every document for the old name. The graph rebuilds itself; there is nothing to update in it.

   | Code | Module document |
   |---|---|
   | `assault/` | [assault.md](../../../docs/architecture/modules/assault.md); levels and spawning: [assault_levels.md](../../../docs/architecture/modules/assault_levels.md); routes: [assault_routes.md](../../../docs/architecture/modules/assault_routes.md) |
   | `open_space/` | [open_space.md](../../../docs/architecture/modules/open_space.md) |
   | `infiltration/` | [infiltration.md](../../../docs/architecture/modules/infiltration.md) |
   | `global/` | [global.md](../../../docs/architecture/modules/global.md); combat and bosses: [global_combat.md](../../../docs/architecture/modules/global_combat.md); enemy AI: [global_enemy_ai.md](../../../docs/architecture/modules/global_enemy_ai.md); hazards and locks: [global_hazards.md](../../../docs/architecture/modules/global_hazards.md) |
   | `boot/`, `cutscenes/`, `dialog/` | [shell.md](../../../docs/architecture/modules/shell.md) |
   | `tests/` | [tests/README.md](../../../tests/README.md) |

3. **Update the module document:** its directory map and the affected mechanic section, with real file paths and
   values read from source.
4. **Update [PROJECT.md](../../../docs/architecture/PROJECT.md)** only when module boundaries, the module map table,
   the autoload set or the shared-systems list changed. The page takes no rules: a code rule goes into
   [the coding standards](../../../docs/standards/gdscript.md), a rule of play onto its page under
   [`docs/game/systems/`](../../../docs/game/systems/).
5. **Rules shared by several elements** have a page in [`docs/game/systems/`](../../../docs/game/systems/): change the
   rule there, with its row in the game reference, and leave only the code in the module file. **A shared component:**
   its integration recipe or list in [global.md](../../../docs/architecture/modules/global.md),
   [global_combat.md](../../../docs/architecture/modules/global_combat.md),
   [global_enemy_ai.md](../../../docs/architecture/modules/global_enemy_ai.md) or
   [global_hazards.md](../../../docs/architecture/modules/global_hazards.md). A ship module:
   [SHIP_MODULES.md](../../../global/ship_modules/SHIP_MODULES.md), until it has a page under `docs/game/upgrades/`.
6. **Update the element's own document:**
   - added: [create it](#create-a-document);
   - changed: [update it](#update-a-document), reading behaviour, values, config settings and states again from the
     `.gd`, the `.tscn` and the `*_config.tres`;
   - renamed or moved: move the document with it, and fix its title, file tree and every link to it;
   - deleted: delete the document and the links to it. A rule that other pages rely on moves to its new home first.

   A **new enemy** owes an `ENEMY.md` with the design checklist, and a row with the same combat verb in
   [enemy-roster.md](../../../docs/enemy-roster.md#roster-at-a-glance).
7. **A trap of one area that fails without a message** also gets one line in the matching file of
   [.claude/rules/](../../rules), with a link to its home. The rule file reminds; the text stays in the home.
8. **[Keep the index](#keep-the-index).**
9. **Update [CLAUDE.md](../../../CLAUDE.md)** only when an instruction changes that every session needs before it
   opens a file: the gate, git, a skill, a trap that crosses every area. A new fact, test or phase never goes there;
   [section 1 of the writing rules](../../../docs/standards/documentation.md#1-before-you-write) names its home.
10. **[Check links](#check-links).**

## Create a document

1. Make sure there is none yet: read the element's row in [game-reference.md](../../../docs/game-reference.md) and the
   text it links to.
2. Find its home and name by the [location rule](../../../docs/standards/documentation.md#2-where-it-goes-and-what-it-is-called).
3. Pick the template from [the template table](../../../docs/standards/documentation.md#11-which-template): enemy, boss,
   hazard or structure, racer, race track piece, ally, enemy weapon family, weapon, pickup, upgrade, system. A kind with
   no template (mission, interactable, player character) takes the
   [shape of an element document](../../../docs/standards/documentation.md#3-shape-of-an-element-document).
4. Read the code: `tools/codegraph/q explain <Class>`, then the script, scene and resources. A value set in a `.tscn`
   or `.tres` beats the script's default.
5. Write. Leave out sections that do not apply and every placeholder of the template. What you cannot confirm is
   marked undecided.
6. Text about the element that sits in a larger page moves to the new document, with a link left in its place.
7. Search the documents for the new page's name in backticks and turn each mention into a link.
8. [Keep the index](#keep-the-index), then [check links](#check-links).

## Update a document

1. Read the document and the code behind the part you are changing.
2. Keep its section order and headings. Do not reshape an older document to a template unless that is the task.
3. A value belongs in `## Stats` only. An older document may also state it in prose or other tables: search for the old
   value and change or remove every copy.
4. Fix the pages that link to it: search for `<folder>/<file>.md`, and for the old anchor if you renamed a heading.
5. Status, name or summary changed: [keep the index](#keep-the-index).
6. A row of [discrepancies.md](../../../docs/discrepancies.md) that your edit resolves is removed.
7. [Check links](#check-links).

## Find missing or outdated documents

**Missing.** In [game-reference.md](../../../docs/game-reference.md):

```bash
grep -n '^|.*not documented yet' docs/game-reference.md                             # no text at all
grep -nE '^\|.*\]\((architecture/|\.\./global/ship_modules/SHIP_MODULES)' docs/game-reference.md  # part of a larger page
```

The check finds an element with no row for the kinds it reads from the code (`_rosters()` in
`tests/integration/test_docs_integrity.gd`), and a page in `docs/game/systems/` with no row under *Gameplay systems*.
The other sections you compare with the code yourself; it does not find a system that has no page yet.

**Outdated.** File dates do not show it: a document can be newer than its code and still be wrong.

1. Read [discrepancies.md](../../../docs/discrepancies.md), so you do not report a known one.
2. List every setting, value, class, method, signal and file the document names.
3. Compare each with the code (`tools/codegraph/q explain <Class>`, then the script, scene and resources).
4. For each sentence about behaviour, read the script that does it.
5. Fix what your task covers. Record the rest in [discrepancies.md](../../../docs/discrepancies.md), under *Undecided*
   when the game may be the side that is wrong.

## Keep the index

[The index rules](../../../docs/standards/documentation.md#10-the-index) say when a row of
[game-reference.md](../../../docs/game-reference.md) is added, changed or removed.

1. Find the category's table. A row is four cells: name with code id, one sentence, status, document.
2. The status label is the same as the `**Status:**` line of the linked document, when it has one.
3. The document cell is one link to the best current text, or exactly `not documented yet`.
4. A new section also goes into `_rosters()` or `SECTIONS_WITHOUT_A_ROSTER` in the check.
5. [Check links](#check-links).

## Check links

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/integration/test_docs_integrity.gd -gexit
```

After a change to an `ENEMY.md` or the roster, run it again with `test_enemy_docs.gd` as the test.

| Message | It means |
|---|---|
| `no such file …` / `no heading #… in …` | a link's file or anchor does not exist: fix the link or the heading |
| `no row for the … '<id>'` | the code has an element the index lacks: add the row |
| `the code has no … '<id>'` | a row is for something removed, or is in the wrong section |
| `a second row for …` / `needs the …'s id in backticks` | one row per element, its id first in the name cell |
| `no row for the system page '…'` / `a second row for the system page '…'` | each page in `docs/game/systems/` has exactly one row under *Gameplay systems* |
| `a row links to the system page '…' itself, without '#…'` | link that row to the whole page, so the two statuses are compared |
| `status '…' is not one of …` / `differs from …` | use one of the four labels, the same as in the document |
| `a row under '## …' says 'not documented yet'` / `links a module page, not a page of its own` | the nine combat sections (enemies, bosses, hazards, structures, enemy weapons, allies, racers, track pieces) need a page of their own per row: write it |
| `the first line after the title is '**Status:** …'` / `no '**Concepts:**' line …` | an element page starts with title, status line, two sentences, `**Concepts:**`; the check applies to a page once it has a status line |
| `no '## Design' section` / `no '## Stats' …` / `no '## Implementation' …` / `'## …' stands before the section it follows` | the three sections in that order (per piece with `###` in `RACE_HAZARDS.md`: `the block '## …' has no '### …'`) |
| `names 'docs/plans/' …` / `history in a heading: …` / `history in the text: …` | no plan path, *Build state*, idea section, phase or task key in a page: say what is true now |
| `a row has four cells …` / `the document cell is one Markdown link …` | fix the row's shape |
| `the table under '## …' is in no list of sections` / `no '## …' section with a row` | step 4 of [Keep the index](#keep-the-index) |
| `enemy template: …` | the enemy template lost something `test_enemy_docs.gd` needs |
| `no points row for …` / `… is worth … in …_config.tres` | *Base points* of [scoring](../../../docs/game/systems/scoring.md) lacks an enemy or has an old value |
| `needs frontmatter …` / `the frontmatter is 'paths:' …` / `not a pattern line …` | a rule file with broken frontmatter would load in every session: copy the form of another rule |
| `the pattern '…' names a folder or file that does not exist` | the rule would never load: fix the pattern |
| `… lines, the limit is …` / `… characters, the limit is …` | a rule file holds reminders and links: move the text to its home |
| `CLAUDE.md: …, the limit is …` | the entry page holds only what every session needs: move the new text to its home |

It reads inline links of the living documents, the skills and the rules, and the size of `CLAUDE.md`. It does not read
records or external links, and it cannot tell whether a sentence or a status is true.

## Separate decisions from proposals

Ask in this order: is it in the code? Is it in a plan the owner approved (`docs/plans/<id>/3-plan.md`)? Or is it only
an idea? A plan is a record: where it and the code differ, the code says what is true. The `4-review.md` beside a plan
holds the reviewer's verdicts (the last one counts), which is not the owner's approval: if you cannot tell that the
owner approved it, mark the question undecided.

| What you have | Label or marker | Where it goes |
|---|---|---|
| it runs in the code | `Implemented`; `Experimental` only when the owner treats it as a trial | stated as fact |
| an approved plan, not built or only partly | `Designed, not implemented` | its row and status line, with a note such as `— partly built` |
| only an idea | `Proposed` | a last section `## Proposals`, never among facts |
| an open question, or you cannot tell | `> **Undecided:** ` | where the question arises |
| a document disagrees with the code or another document | none | a row in [discrepancies.md](../../../docs/discrepancies.md), both sides |

The exact rules are in [status, undecided, proposals, discrepancies](../../../docs/standards/documentation.md#7-status-undecided-proposals-discrepancies).
