# How to write game documentation

These rules apply to every page about the game: element documents, shared pages and the index. The map of `docs/`
is [README.md](../README.md). The templates are in `docs/standards/templates/` (section 11).

## 1. Before you write

- **Read the code first.** `tools/codegraph/q explain <Class>` shows what a class is and who uses it. The code wins
  over any document.
- **Never invent** a mechanic, a value or a reason. What you cannot confirm is marked undecided (section 7).
- **One page, one purpose.** A page is about one element or one shared rule.
- **Find the fact's home** before adding text. A fact is written in one place; everything else links to it.

| Kind of fact | Home |
|---|---|
| One element's behaviour and values | that element's document |
| Rules of play shared by several elements | `docs/game/systems/<id>.md` |
| How a shared component works and how to use it | [global.md](../architecture/modules/global.md), [global_combat.md](../architecture/modules/global_combat.md), [global_enemy_ai.md](../architecture/modules/global_enemy_ai.md), [global_hazards.md](../architecture/modules/global_hazards.md) |
| Project-wide code conventions | [gdscript.md](gdscript.md) |
| How to write a test | [tests/README.md](../../tests/README.md) |
| Why something was built that way | the epic's dossier in `docs/epics-done/` |
| An instruction every AI session needs before it opens a file | [CLAUDE.md](../../CLAUDE.md), only that |
| A reminder for one area of files | [.claude/rules/](../../.claude/rules) |

## 2. Where it goes and what it is called

An element with its own scene folder has its document in that folder. Any other element has
`docs/game/<category>/<id>.md`, where `<category>` is `weapons`, `upgrades`, `pickups`, `interactables`,
`missions` or `systems`, and `<id>` is the id the code uses, in `snake_case` (`sniper_shot`).

A folder appears with its first document. Never leave a redirect stub where a page used to be. "Later" below means
that no such page exists yet.

| Element | Home |
|---|---|
| Enemy, stationary enemy, boss | `ENEMY.md` in its scene folder |
| Hazard / structure / racer | `HAZARD.md` / `STRUCTURE.md` / `RACER.md` in its scene folder |
| Ally | `ALLY.md` in its scene folder (later) |
| Player character | `PLAYER.md` in its scene folder: `assault/scenes/player/`, `open_space/scenes/entities/player/`, `infiltration/scenes/entities/player/` (later) |
| Race track pieces | one shared page, [RACE_HAZARDS.md](../../assault/scenes/race/track/RACE_HAZARDS.md) |
| Enemy weapon family | one page per family in its folder under `assault/scenes/projectiles/`, named after the family: [BEAMS.md](../../assault/scenes/projectiles/enemy_beams/BEAMS.md), [MINES.md](../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md), [ROUNDS.md](../../assault/scenes/projectiles/enemy_bullet/ROUNDS.md), [ROCKETS.md](../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md). An enemy weapon with exactly one firer is a section of the firer's document (the hijack pulse in the Hacker Frigate's). The bombs and the torpedo have [BOMBS.md](../../assault/scenes/projectiles/enemy_ordnance/BOMBS.md) in `assault/scenes/projectiles/enemy_ordnance/` |
| Main weapon, sub-weapon | `docs/game/weapons/<id>.md` (later). Their projectile folders get no page |
| Ship module, permanent upgrade | `docs/game/upgrades/<id>.md` (later); until then modules stay in [SHIP_MODULES.md](../../global/ship_modules/SHIP_MODULES.md) |
| Pickup | `docs/game/pickups/<id>.md` (later) |
| Interactable | `docs/game/interactables/<id>.md` (later) |
| Lore log | no page of its own: a row on the page of the interactable that shows it, `info_log_interactable.md` (later) |
| Destination and its missions | one page per destination, `docs/game/missions/<id>.md` with `<id>` = `edelia`, `voeter_k05m` or `fortuna_station`; each mission is a `##` section there (later) |
| Gameplay system | `docs/game/systems/<id>.md` |

A kind of element that is not in the table: choose by the location rule and add a row to the table in the same change.

A variant without its own file is a paragraph under `## Variants` of its base's document, naming the variant's
directory in backticks. For enemies, `tests/integration/test_enemy_docs.gd` lists which directories are covered
this way (`VARIANTS`).

## 3. Shape of an element document

The order is fixed. A section that does not apply is left out, not filled with "none".

1. `# <Name> — <role>`
2. `**Status:** <label>[ — note]`
3. Two sentences that stand alone: what it is, and what the player has to do about it.
4. `**Concepts:**` links to shared pages, when there are any.
5. `**On this page:** ` links to the main headings, in any page longer than 100 lines, system pages included.
6. `## Design`: what the player meets. No class names, file names or node names.
7. `## Stats`: the only place with numbers. A table `Property | Value | Setting`, where *Setting* is the exported
   name or resource field the value comes from.
8. `## Implementation`: scenes, scripts, settings, signals, how it is spawned, tests, files. Says how, never why it
   is fun.
9. `## Proposals`, only when there are any.

An enemy document also has a design checklist and may have variants; the enemy template places them.

## 4. Behaviour

- Present tense.
- Order: the trigger, then what happens, then how it ends.
- Say what the player sees before it hurts.
- Name the mode when Assault and Open Space differ.
- Prose names a value ("the dash telegraph"); it does not repeat the number.

## 5. Interactions and dependencies

Use a table. The rule is written once, on the side that owns it; the other side links to it.

| With | What happens | Where it is defined |
|---|---|---|
| the other element or system | one sentence | a link to the owning page or section |

A dependency the player cannot see (a component, a signal, an autoload) belongs under `## Implementation`.

## 6. Links

- Link documents with relative Markdown links, never a bare path in backticks. Code paths stay in backticks.
- The one exception is a document that does not exist yet: name it in backticks, and whoever creates it turns the
  name into a link.
- Link to a heading only when the target is one part of a long page.
- Renaming a heading or moving a page means fixing every link to it.

## 7. Status, undecided, proposals, discrepancies

The status is exactly one of four labels. A note may follow after ` — `: `Implemented — placed nowhere`.

| Label | Use it when |
|---|---|
| `Implemented` | it runs in the game's code |
| `Experimental` | it runs, but the owner treats it as a trial or prototype |
| `Designed, not implemented` | an approved plan exists; the code does not, or only partly |
| `Proposed` | it is only an idea |

"Not play-tested" is not a status; it goes under known gaps.

- **Undecided:** an open question, anywhere in a document, is a line starting `> **Undecided:** `. A statement
  without this marker means "true in the code today".
- **Proposals** stand only in a last section `## Proposals`, never among facts.
- **Discrepancies:** when a document disagrees with the code, or two documents disagree, add a row to
  [discrepancies.md](../discrepancies.md). Record both sides; do not choose silently. Updating a page that your own
  change made wrong is not a discrepancy: just update it.
- **Keep knowledge.** Delete text only when it has a new home, and say where in your report.

## 8. Numbers

Write a value once, in the `## Stats` table of the element that owns it. A comparison table is allowed only when
the comparison is the subject of the page, and it names the setting of each value.

## 9. Formatting

- One `#` heading per file.
- Sentence-case headings, with no phase numbers or task keys.
- Tables for data, prose for behaviour.
- Fenced code blocks name a language.
- Lines of about 120 characters.
- Short, plain sentences. No project history in element documents.

## 10. The index

[game-reference.md](../game-reference.md) lists all game content, one row per element, in one table per category.

- **Add** a row in the change that adds the element, or when a plan for it is approved.
- **Change** it when the name, the status, the one sentence or the best document changes.
- **Remove** it only when the element leaves the code and no approved plan brings it back.
- Every page in `docs/game/systems/` has one row under *Gameplay systems*, linked without a heading; the gate checks
  it (`tests/integration/test_docs_integrity.gd`).

| Column | What it may hold |
|---|---|
| Name | the display name and the code id in backticks. In the sections checked against the code, the first word in backticks must be the id; in the other sections the id is optional |
| What it is | one sentence, for a reader who has not seen the game, without numbers |
| Status | one of the four labels of section 7, with an optional note |
| Document | one link to the best current text, which may go to a heading; with no document, exactly `not documented yet` |

- Write a pipe inside a cell as `\|`.
- Do not copy verbs, sizes or ranges from [enemy-roster.md](../enemy-roster.md). The enemy sections link once to its
  [Roster at a glance](../enemy-roster.md#roster-at-a-glance).

## 11. Which template

| Category | Template |
|---|---|
| Enemy, stationary enemy, enemy variant | [enemy.md](templates/enemy.md) |
| Boss, or a large ship with parts and a phase ladder | [boss.md](templates/boss.md) |
| Hazard, structure | [structure_hazard.md](templates/structure_hazard.md) |
| Racer | [racer.md](templates/racer.md) |
| Race track piece | [race_track_piece.md](templates/race_track_piece.md) |
| Ally | [ally.md](templates/ally.md) |
| Enemy weapon family | [enemy_weapon_family.md](templates/enemy_weapon_family.md) |
| Main weapon, sub-weapon | [weapon.md](templates/weapon.md) |
| Pickup | [pickup.md](templates/pickup.md) |
| Ship module, permanent upgrade | [upgrade.md](templates/upgrade.md) |
| Gameplay system | [system.md](templates/system.md) |

Missions, interactables and player characters have no template yet: use the shape in section 3.
