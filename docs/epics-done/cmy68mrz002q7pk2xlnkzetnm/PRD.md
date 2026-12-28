# Documentation foundation: audit, target structure, writing standards, game reference index and docs skill — PRD

## The ask

Phase 1 of the idea *Project Documentation & Development Standards Overhaul*.

### The epic

> The project has a lot of documentation, but it is uneven and hard to navigate. Enemies, hazards, structures and racers have documents beside
> their scenes, while weapons, pickups, upgrades and many mechanics are only covered inside very large module docs, and no page lists the
> game's content. This phase audits the existing docs, CLAUDE.md, skills, Claude Code configuration and relevant source, then records gaps,
> duplication, and contradictions between docs and code. From that it fixes a target structure, including whether element documents stay
> beside their scenes or move under `docs/`, since tests, skills and links depend on today's locations. It then delivers the documentation
> writing standards, templates per category, and a concise global game reference in `docs/` that lists every significant element with a
> one-sentence description, its status, and a link to its best current documentation or a visible 'not documented yet' mark. The existing
> `updating-project-docs` skill is extended or replaced by one reusable game-documentation skill, so two skills never compete, and an
> automated check covers broken links and missing index entries. No game behaviour changes, no knowledge is removed, and anything unclear is
> marked undecided rather than invented.

### The phase's scope

> Section 7 Stage 1 (project audit and proposed target structure) and Stage 2 (documentation architecture) in full. Section 1: the directory
> structure, grouping and rule for shared concepts, but not the writing or migration of individual element documents. Section 2 in full: the
> global game reference, with entries for all existing elements and gaps marked. Section 3 in full: writing standards, naming, required
> sections, formatting, cross-reference rules, handling of undecided or experimental mechanics, templates per category (at least enemies,
> bosses, structures and hazards, weapons, items and pickups, upgrades, gameplay systems), and the documentation skill with all six listed
> abilities. Section 6 as binding rules in the standards: status labels for implemented / designed but not implemented / experimental /
> proposed, and a place to record discrepancies, filled with what the audit finds. From Section 7 Stage 6, only the link and index integrity
> check, run on what this phase creates. One or two existing documents may be converted to prove the templates. CLAUDE.md is only changed to
> point to the new entry points. Expected results 4, 5 and 6, and the foundation for 1 and 2.

### Original idea

> # Project Documentation & Development Standards Overhaul
>
> I want you to improve the development harness and project documentation in:
>
> The primary goal is to establish a well-organized, scalable documentation system and a consistent set of development standards. The project
> should be easy to navigate, maintain, and extend as the game grows.
>
> Do not simply generate new documents. First, analyze the existing project, understand its architecture, mechanics, and current
> documentation, and then reorganize and improve what already exists.
>
> ## 1. Project Structure & Documentation
>
> Establish a clear and scalable project structure, with a dedicated `docs` directory.
>
> Every significant game element must have its own descriptive Markdown document. This includes:
>
> - Enemies and enemy variants.
> - Bosses and minibosses.
> - Structures and environmental objects.
> - Weapons and equipment.
> - Items and pickups.
> - Player upgrades and progression systems.
> - Gameplay mechanics and systems.
> - Other significant gameplay elements.
>
> Group documents into logical subdirectories. The structure should be intuitive and easy to navigate.
>
> Each document should contain enough information to understand the element independently, including its purpose, behavior, mechanics,
> interactions, and implementation considerations where applicable.
>
> Avoid unnecessary duplication. Shared concepts should be documented centrally and referenced through links.
>
> ## 2. Global Game Reference
>
> Create a central document inside `docs` that acts as a global index of the game's content.
>
> It should provide a very brief overview of every documented game element, grouped by category.
>
> For each entry, include:
> - Name.
> - One-sentence description.
> - Link to its detailed documentation.
>
> This document should serve as the primary entry point for understanding the game's content without having to browse through every individual
> document.
>
> Keep it concise. It is an index, not a replacement for detailed documentation.
>
> ## 3. Documentation Standards & Skills
>
> Create a dedicated set of rules defining how game documentation must be written.
>
> The objective is to ensure that all documents follow consistent structures, terminology, formatting, and levels of detail.
>
> These standards should define:
> - Document structure and naming conventions.
> - Required sections for different types of game elements.
> - Markdown formatting conventions.
> - How to describe gameplay behavior and mechanics.
> - How to document interactions and dependencies between systems.
> - How to document implementation details without mixing them with game design specifications.
> - How to reference other documents.
> - How to handle incomplete, undecided, or experimental mechanics.
>
> Not every document should use an identical template. Define appropriate templates for different categories, such as enemies, bosses,
> weapons, upgrades, and gameplay systems.
>
> Additionally, create a dedicated Claude Code skill that supports this documentation system.
>
> The skill should help Claude:
> - Create new documentation following the established standards.
> - Update existing documents while preserving consistency.
> - Identify missing or outdated documentation.
> - Maintain the global game reference and its links.
> - Check cross-references and documentation integrity.
> - Distinguish confirmed design decisions from assumptions and proposals.
>
> The skill should be reusable and applicable whenever working with game documentation in this project.
>
> ## 4. Reduce and Refactor CLAUDE.md
>
> The current `CLAUDE.md` should be significantly reduced in size.
>
> It should primarily contain essential project instructions and serve as an entry point to the rest of the development harness.
>
> Review its existing contents and identify information that can be moved into:
> - Dedicated documentation files.
> - Claude Code rules.
> - Specialized skills.
> - Other appropriate project-level configuration files.
>
> Do not blindly remove information. Preserve all relevant instructions and knowledge by migrating them to appropriate locations.
>
> The resulting `CLAUDE.md` should be concise, clearly structured, and focused on instructions Claude needs to understand before starting work.
>
> ## 5. Code Development Standards
>
> Establish dedicated coding rules for the project, with a strong focus on Godot 4.5 and GDScript best practices.
>
> The goal is to maintain clean, modular, reusable, and maintainable code.
>
> Cover areas such as:
>
> - Godot architecture and scene organization.
> - Reusable components and composition over unnecessary inheritance.
> - Separation of responsibilities.
> - Signals and event-driven communication.
> - Resource-based data definitions where appropriate.
> - State machines and gameplay logic organization.
> - Naming conventions and code formatting.
> - Type safety and static typing.
> - Performance considerations.
> - Avoiding unnecessary coupling between systems.
> - Proper separation of game logic, presentation, and UI.
> - Reusability and extensibility of gameplay systems.
>
> Pay particular attention to avoiding monolithic scripts and tightly coupled scenes.
>
> Prefer small, reusable components with clearly defined responsibilities. However, do not introduce unnecessary abstractions or overengineer
> simple systems.
>
> These standards should be practical and specific to Godot 4.5, rather than generic programming guidelines.
>
> ## 6. Preserve Existing Project Knowledge
>
> This is particularly important:
>
> - Do not invent game mechanics, enemy behaviors, item properties, or design decisions.
> - Treat the existing project implementation and documentation as the source of truth.
> - Preserve existing design decisions unless there is a clear reason to flag an inconsistency.
> - If something is unclear, mark it as undecided rather than making assumptions.
> - Do not remove useful information during documentation restructuring.
> - Ensure that documentation accurately reflects the actual implementation whenever implementation details are documented.
> - Clearly distinguish between implemented, designed but not implemented, experimental, and proposed features.
>
> If you discover contradictions between existing documents and the implementation, document the discrepancy rather than silently choosing one
> version.
>
> ## 7. Execution Plan
>
> Work through the task in stages:
>
> **Stage 1 — Project Audit**
> - Inspect the existing project structure.
> - Review `CLAUDE.md`, existing documentation, Claude Code configuration, skills, and relevant source code.
> - Identify existing documentation gaps, duplication, and organizational problems.
> - Propose a target structure before making substantial changes.
>
> **Stage 2 — Documentation Architecture**
> - Create the new documentation directory structure.
> - Establish document templates and writing standards.
> - Create the global game reference.
>
> **Stage 3 — Documentation Migration**
> - Migrate existing project knowledge into the new structure.
> - Create missing documentation for significant game elements.
> - Verify links and cross-references.
> - Avoid duplicating information.
>
> **Stage 4 — Claude Code Harness**
> - Refactor `CLAUDE.md`.
> - Create or update specialized rules.
> - Implement the documentation skill.
> - Ensure all configuration files reference each other correctly.
>
> **Stage 5 — Code Standards**
> - Establish Godot 4.5 coding rules.
> - Organize them so they are easy to discover and follow.
> - Ensure they complement rather than duplicate the main project instructions.
>
> **Stage 6 — Final Validation**
> - Check the resulting directory structure.
> - Verify Markdown links and references.
> - Check for missing or duplicated information.
> - Verify that Claude Code can discover and use the created rules and skills.
> - Ensure the resulting harness is internally consistent.
>
> ## Expected Result
>
> At the end, I want:
>
> 1. A clean and scalable project directory structure.
> 2. A comprehensive but well-organized Markdown documentation system.
> 3. Individual documents for all significant game elements.
> 4. A global game content index with links to detailed documents.
> 5. Consistent documentation templates and writing rules.
> 6. A reusable Claude Code skill for maintaining game documentation.
> 7. A significantly smaller and cleaner `CLAUDE.md`.
> 8. Dedicated Godot 4.5 coding standards and rules.
> 9. A cohesive development harness where all instructions, rules, skills, and documentation work together.
>
> Prioritize maintainability, consistency, discoverability, and long-term scalability.
>
> Do not stop after producing a plan. Execute the changes, validate the result, and provide a summary of what was created, modified, migrated,
> and any remaining issues.

## Player-facing goal

None: the game does not change. The reader is whoever works on the project. They can open one page, see everything in the game, and follow one
link to its best description, or see that it has none.

## Scope

**In:** the audit; where each kind of document lives; the writing rules and seven templates; a map of `docs/`; the game reference; the list of
discrepancies; one documentation skill; a check for broken links and missing index rows; two documents rewritten to prove the templates;
pointers from the entry pages.

**Out, for later phases:** writing or moving element documents; splitting `SHIP_MODULES.md`; archiving old plans and specs; templates for
racers, missions, interactables, allies and player characters; shrinking `CLAUDE.md`; `.claude/rules/`; the coding standards; fixing the game
where it may be wrong, and correcting documents this phase only records.

## Constraints

- No `.tscn`, `.tres` or game `.gd` file changes. The only code is one test.
- The gate runs `test_enemy_docs.gd`, so `ENEMY.md` files keep their place and headings.
- `docs/plans`, `docs/epics-done` and `docs/ideas` are the board's paths, and `docs/architecture` is a hook's.
- The code wins over documents. Nothing is invented; unknown is marked undecided.
- The project runs on Godot 4.6, not the 4.5 the idea names.
- The weapon-loadout epic was running and edits some of the same files.

## Open questions at the time

The plan put four choices to the owner, each with a default. The defaults were built; this run saw no owner notes that change them.

| Question | Default, as built |
|---|---|
| Do element documents stay beside their scenes? | Yes; the rest goes to `docs/game/` |
| May the new skill replace the old one? | Yes |
| Infiltration `Experimental`, race `Implemented` but not openable from the hub, Voeter K05M assault mission `Proposed`? | Yes to all three |
| Fix the places where the game may be wrong? | No; recorded as undecided |

## Tasks (verbatim)

**t1 — Clear writing rules, a template for each kind of game element, and a map of the docs folder**

> Write docs/standards/documentation.md (rules only, at most 200 lines), the seven templates in docs/standards/templates/, and docs/README.md, which separates current pages from history. Read the example documents each template is based on first. Pages that later tasks create (the discrepancy list and the game reference) are named in backticks, not linked. Do not create docs/game-reference.md itself. Nothing else changes yet.

**t2 — A broken link in any current document fails the automatic check, and the two broken ones are fixed**

> Write tests/integration/test_docs_integrity.gd with the link and heading check over all living documents, and the check that the enemy template still satisfies the enemy gate. Watch it fail on the two broken links in docs/architecture/modules/global.md, then fix those two links and nothing else in that file.

**t3 — One page lists every place where the documents and the game disagree**

> Write docs/discrepancies.md with its short rules and two tables: the document is wrong, and undecided because the game may be wrong. Fill it from section 5 of docs/plans/cmy68mrz002q7pk2xlnkzetnm/1-context.md, checking every row again in the code. Fix none of them. Add the page to docs/README.md, and turn its name in docs/standards/documentation.md into a link.

**t4 — The game reference lists every enemy, boss, hazard, structure, enemy weapon, ally and racer, with status and link**

> Create docs/game-reference.md with its introduction and the part A sections. Write the check first: extend tests/integration/test_docs_integrity.gd with the index checks and the rosters of these sections, see it fail, then write the rows from the code. A mismatch you meet between a document and the code goes in docs/discrepancies.md. Add the page to docs/README.md, and turn its name in docs/standards/documentation.md and docs/discrepancies.md into a link.

**t5 — The game reference also lists every weapon, module, upgrade, pickup, log, mission and gameplay system**

> Add the part B sections to docs/game-reference.md. First extend the check in tests/integration/test_docs_integrity.gd with the remaining rosters (weapons, sub-weapons, modules, pickups, interactables) and the full lists of sections, see it fail, then write the rows from the code. Read the state of the weapon loadout from the code on the day. Mismatches go in docs/discrepancies.md.

**t6 — One documentation skill creates, updates, audits and indexes game documents, and replaces the old one**

> Write .claude/skills/game-documentation/SKILL.md, delete .claude/skills/updating-project-docs/, and change the name in the live places the plan lists, including one line in the running loadout epic's plan. Keep every trigger and every still-correct step of the old skill. Try the skill on one real case per ability.

**t7 — The big asteroid document follows the new template and no longer says its shards fly faster**

> Rewrite assault/scenes/hazards/big_asteroid/HAZARD.md in place with the structure and hazard template, using the game-documentation skill. Read every value from the code. Remove its row from docs/discrepancies.md. If the template does not fit, improve the template.

**t8 — The scoring rules are correct again, cover the whole roster, and fail the check when a point value changes**

> Move docs/scoring_guide.md to docs/game/systems/scoring.md and rewrite it with the system template, using the game-documentation skill. Write the points check first in tests/integration/test_docs_integrity.gd. Fix the errors the audit found, in this page and the one in the internals page, change the live links, and remove the resolved rows from docs/discrepancies.md.

**t9 — The main entry pages lead to the new index and rules, and the epic is closed with a report**

> Add the pointers to CLAUDE.md, docs/architecture/PROJECT.md and docs/game-structure.md, correct the GUT patch count, bring docs/plans/README.md and docs/epics-done/README.md up to date, and add the entry for the new test to tests/README.md. Then write the epic dossier and the as-built section of the idea's decision log, with the counts the next phase needs.
