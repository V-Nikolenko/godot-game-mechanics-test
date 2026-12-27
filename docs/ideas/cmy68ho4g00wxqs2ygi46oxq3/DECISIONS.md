# Decision log — Project Documentation & Development Standards Overhaul

Shared across every phase of this idea. Append only; each phase owns its own section.

## Phase 1 - Documentation foundation: audit, target structure, writing standards, game reference index and docs skill (2026-12-28)

Plan: `docs/plans/cmy68mrz002q7pk2xlnkzetnm/3-plan.md`; audit: `1-context.md` beside it. Decisions marked (owner) are defaults the
owner can still change when approving the plan.

**Where documents live** (owner)
- An element with its own scene folder has its document there: `ENEMY.md` (bosses too), `HAZARD.md`, `STRUCTURE.md`, `RACER.md`, later
  `ALLY.md` and `PLAYER.md`. Everything else is `docs/game/<category>/<id>.md`, category `weapons` / `upgrades` / `pickups` /
  `interactables` / `missions` / `systems`, id as in the code.
- Shared pages: one page per destination (`edelia`, `voeter_k05m`, `fortuna_station`) with a section per mission; lore logs on the page of
  `info_log_interactable`; race track pieces in `RACE_HAZARDS.md`; one page per enemy weapon family beside its scenes.
- No redirect stubs. `docs/plans`, `docs/epics-done`, `docs/ideas` and `docs/architecture` do not move.
- Each fact has one home: element document; `docs/game/systems/` for shared rules of play; `global.md` for shared components; `PROJECT.md`
  for code conventions; `tests/README.md` for tests; dossiers for history.

**Entry points**
- `docs/README.md` (map), `docs/game-reference.md` (index of content), `docs/standards/documentation.md` and `docs/standards/templates/`
  (`enemy`, `boss`, `structure_hazard`, `weapon`, `pickup`, `upgrade`, `system`), `docs/discrepancies.md`.
- `PROJECT.md` stays the hub for code; the game reference is the hub for content.

**Shape of a document**
- Title with role, `**Status:**`, two-sentence summary, `**Concepts:**`, then `## Design`, `## Stats` (the only place with numbers, each with
  its setting), `## Implementation`, optional `## Proposals`. One file per element; design has no class or file names.
- Enemy documents also keep the exact headings `test_enemy_docs.gd` requires.
- Status labels, exactly four: `Implemented`, `Experimental`, `Designed, not implemented`, `Proposed`; a note may follow ` — `.
  "Not play-tested" is a known gap, not a status. Undecided points: a line starting `> **Undecided:** `.
- Infiltration is `Experimental`; the race is `Implemented — cannot be opened from the hub`; the Voeter K05M assault mission, a menu entry
  without a level, is `Proposed` (owner).
- Documents link to each other with real links. A page that does not exist yet is named in backticks; whoever creates it makes the links.

**The index**
- Four columns: Name with the code id, What it is, Status, Document. No numbers in the sentences.
- The next phase's work list is every row that says `not documented yet`, plus every row whose link goes into `docs/architecture/` or
  `SHIP_MODULES.md`. Variants and race track pieces share a page for good.

**The check**
- `tests/integration/test_docs_integrity.gd`: links and headings in all living documents, one index row per id in the code's lists and
  folders, statuses, the enemy template against the enemy gate, and base points in the scoring page. Gameplay systems, enemy weapon
  families, missions and lore logs are not swept. It cannot tell whether a sentence is true.

**The skill** (owner)
- `game-documentation` replaces `updating-project-docs`. Procedures live in the skill, rules in `docs/standards/`.
- One line of the running weapon-loadout plan is changed to the new skill name.

**Discrepancies**
- Documents that are wrong are recorded, not fixed, except the ones this phase converts or whose link is broken. Where the game may be the
  wrong side, the row is *Undecided* and the owner decides (six cases, and the racers' 10 shield charges).

**Deferred to later phases**
- Writing and moving element documents, splitting `SHIP_MODULES.md`, archiving `docs/superpowers` and `docs/race-improvements`.
- Templates for racers, missions, interactables, allies and player characters (their homes are decided).
- Shrinking `CLAUDE.md` (this phase only adds pointers), `.claude/rules/`, and the tracked personal files
  `.claude/settings.local.json` and `.claude/worktrees/`.
- Coding standards: `docs/standards/gdscript.md`, written for **Godot 4.6** (the project's version), not 4.5.
