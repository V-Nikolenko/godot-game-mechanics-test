# Claude Code harness and code standards: a short CLAUDE.md, scoped rules and Godot 4.6 coding rules — PRD

## The ask

Phase 2 of the idea *Project Documentation & Development Standards Overhaul*.

### The epic

> CLAUDE.md is about 118 KB and is loaded into every session, and most of it is per-phase detail about single enemies, levels and tests. This phase turns it into a short entry point with only what an agent must know before starting work. Everything else moves to a suitable home: the element's or module's document, tests/README.md, a Claude Code rule that loads only for matching files, or a skill. A migration record says where each part went, or which existing text already covers it, so nothing is lost. The phase also writes dedicated Godot and GDScript coding standards from the project's real conventions, for Godot 4.6, because the project runs 4.6 and not the 4.5 the idea names. Today such conventions are spread over CLAUDE.md and a section of more than 500 lines in PROJECT.md, so the standards become the one home for general code rules and the other pages link to them. The skills and documents that tell agents to add knowledge to CLAUDE.md are changed, and an automatic check covers its size and the links inside rules and skills, so it does not grow back. This comes before the content documents because every later task reads CLAUDE.md, and because those documents need to know where its knowledge went. No game behaviour changes, no existing game code is refactored, and no new element or system documents are written. The weapon-loadout epic may still be editing CLAUDE.md and the module documents, so the plan must work from their state on the day and keep that epic's remaining tasks valid. In the outline, shared gameplay systems now come before the element documents, so that enemy, weapon and upgrade pages can link to finished shared pages instead of sections that move later.

### The phase's scope

> Covers Section 4 in full, Section 5 in full, Section 7 Stages 4 and 5, expected results 7 and 8, and the harness part of expected result 9. Section 6 applies as a binding rule to everything that is moved.
>
> 1. Section 4, CLAUDE.md:
> - Review all of its content and reduce it to a concise, clearly structured entry point. The plan sets the target size; Claude Code's guidance found in phase 1 is under 200 lines.
> - Move every instruction and fact to a home that exists today (ENEMY.md and similar documents, module documents, PROJECT.md, tests/README.md), to a path-scoped file in .claude/rules/, to a skill or to other project configuration. Follow the homes fixed in docs/standards/documentation.md. Do not only shift the bulk into PROJECT.md or into rules that always load.
> - Merge with text that already covers a fact instead of adding a second copy. Check doubtful facts against the code and record contradictions in docs/discrepancies.md.
> - Keep a migration record of where each part went.
> - Keep these instructions effective: feature workflow, documentation skill, art skill, git and branch rules, test gate, resource UID rules, code graph, and the traps that cause silent failures.
> - Correct the comments, tests, skills and documents that cite CLAUDE.md for a rule that moved.
>
> 2. Section 5, coding standards (planned home docs/standards/gdscript.md):
> - Cover every listed area: Godot architecture and scene organisation; reusable components and composition over inheritance; separation of responsibilities; signals and event-driven communication; resource-based data; state machines and gameplay logic; naming and formatting; type safety and static typing; performance; coupling; separation of logic, presentation and UI; reuse and extensibility; avoiding monolithic scripts and tightly coupled scenes; avoiding overengineering.
> - Write them for Godot 4.6 and record the difference from the 4.5 in the idea.
> - Base them on existing conventions, make them practical, and move the general code rules in PROJECT.md's Conventions section there without duplication. Where existing code differs from a rule, say so and do not refactor it.
> - Make them easy to discover while working on scripts and scenes.
>
> 3. Stage 4, a coherent harness:
> - Make CLAUDE.md, rules, skills, docs/README.md, PROJECT.md and settings refer to each other correctly.
> - Update the feature-workflow and game-documentation skills, including when a change may touch CLAUDE.md at all.
> - Extend the documentation check to the links in .claude/rules/ and .claude/skills/, which it does not read today, and add a guard on the size of CLAUDE.md.
> - Settle the tracked personal files .claude/settings.local.json and .claude/worktrees/.
> - Verify that Claude Code discovers and loads the rules and skills.
>
> Not covered: new element or system documents, corrections of element documents beyond what moved text needs, splitting module documents, sorting old documents, and the final validation of the whole system.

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

None. The game does not change. The people who benefit are the owner and the AI sessions that work on the project: a session starts with
a short instruction file, finds detail on the page that owns it, and has one page of code rules.

## Scope

**In:** reducing `CLAUDE.md`, moving its knowledge with a written record, the coding standards, seven rule files, the three skills, the
documentation check, the tracked personal files, and a closing proof that a session loads all of it.

**Out:** new element or system documents, splitting or shortening the module pages and `tests/README.md`, the system bullets left in
`PROJECT.md` → *Conventions*, refactoring code to meet the standards, GDScript warnings, the board's prompt and `/agent/verify.sh`, and
the final validation of the whole documentation system. These are later phases, or the owner's own.

## Constraints

- No `.tscn`, `.tres` or game `.gd` file is edited.
- The source of the moved text is `CLAUDE.md` and `PROJECT.md` at commit `1142efbe`. Copy first, delete last.
- One home per fact. The code wins over a document. Nothing is invented.
- Limits: `CLAUDE.md` 200 lines and 12,000 characters; a rule file 40 lines and 4,000 characters.
- Records (`docs/epics-done/`, `docs/ideas/` apart from `DECISIONS.md`, other plan directories) are never edited.

## Open questions at the time

The plan put five choices to the owner, each with a default. The tasks were built with the defaults. No note from the owner that changes
one is recorded.

| Question | Built |
|---|---|
| How large may the instruction file get? | 200 lines and 12,000 characters, checked by the gate |
| Accept five new coding rules? | Yes, for new and changed code, as advice |
| May the personal settings file and three empty folders leave the project? | Yes (the owner copies the settings file before pulling) |
| Who pushes after a board run? | The board commits and pushes |
| Will the owner shorten the board's prompt? | Not decided here; a proposed text is in [REPORT.md](REPORT.md#for-the-owner) |

## Tasks (verbatim)

### t1: One page of coding rules for Godot 4.6, taken from how the project is really written

Write `docs/standards/gdscript.md` with the 14 fixed headings. Move the 20 general bullets out of `PROJECT.md` → *Conventions* (the heading and the system bullets stay; the *Testing* bullet is t11's). Link the page from `docs/README.md`, the writing rules and `PROJECT.md`. Save `check_migration.py` exactly as section 4.1 gives it and write the first migration record, `migration/code_rules.md`. `CLAUDE.md` is not edited.

### t2: The AI working instructions read the coding rules before writing code, and stop growing CLAUDE.md

Update the `feature-workflow` skill (router and `references/epic-prep.md`) the `game-documentation` skill and one line of `pixel-art-generation`: read the coding standards before writing code, reviewers check against them, preparation runs look things up in `PROJECT.md` instead of reading it whole, and `CLAUDE.md` changes only for an instruction every session needs. Early in the order, because tasks of other epics use these skills.

### t3: The rules for projectiles, armour and difficulty, and a list of what a new enemy owes, are found in the documents

Move this area of `CLAUDE.md` (lines 56–70, 89–115, 142–146, 254, 272–284) to `global.md`, `assault.md`, the element documents and `tests/README.md`. Add the short list *What a new enemy owes* to `tests/README.md`. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/projectiles_enemy_duties.md`. `CLAUDE.md` itself is not edited.

### t4: Everything the instruction file knows about the Carrier and the Heavy Gunship is in their own documents

Move lines 127–129 and 131–136 to the two `ENEMY.md` files and the level 1 part of `assault.md`, merging with what is there. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/carrier_gunship.md`. `CLAUDE.md` itself is not edited.

### t5: Everything the instruction file knows about bosses, destructible parts and capital wrecks is in the documents

Move lines 47, 116–126, 137–141 and 147–178 to the documents of the Space Fortress, the Dreadnought, the wrecks and the Support Ship, and to `global.md` and `assault.md`. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/bosses_wrecks.md`. `CLAUDE.md` itself is not edited.

### t6: Everything the instruction file knows about hazards, mines, beams and structures is in the documents

Move lines 179–221 to `MINES.md`, `BEAMS.md`, the hazard, structure and enemy documents, `global.md` and `assault.md`. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/hazards_mines_beams.md`. `CLAUDE.md` itself is not edited.

### t7: Everything the instruction file knows about jamming, EMP and the Hacker Frigate is in the documents

Move lines 222–246 to `global.md`, the documents of the jamming structures, the turret group and the Hacker Frigate, and the level 1 part of `assault.md`. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/jamming.md`. `CLAUDE.md` itself is not edited.

### t8: Everything the instruction file knows about enemy routes, cues and the level clock is in the Assault page

Move lines 255–259 and 474–486 to the route and clock sections of `assault.md`, and single ships' cues to their `ENEMY.md`. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/routes.md`. `CLAUDE.md` itself is not edited.

### t9: Everything the instruction file knows about level layouts, their checks and level 1 is in the Assault page

Move lines 247–253, 260–265 and 442 to the layout sections of `assault.md`. Much of 265 and 442 is history. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/layouts.md`. `CLAUDE.md` itself is not edited.

### t10: Everything the instruction file knows about encounters, squad messages and the hub is in the documents

Move lines 130, 266–271 and 443–462 to `open_space.md`, `global.md` and the *Squad reactions* sections of the enemy documents. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/encounters_hub.md`. `CLAUDE.md` itself is not edited.

### t11: Everything the instruction file knows about tests is in the test guide, and the guide no longer says that leaks pass the gate

Compare lines 285–441, 463–473 and 487–520 with `tests/README.md` and move what it lacks; tests of one element go to its document. Do the same with the *Testing* bullet of `PROJECT.md` and delete that bullet. Correct the outdated statements about leaks. Record: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/tests.md`. `CLAUDE.md` itself is not edited.

### t12: Opening a script, scene, test or level brings up the few rules that matter there, and a broken reminder fails the check

Write the seven files in `.claude/rules/`. First extend `tests/integration/test_docs_integrity.gd`: links in skills and rules, frontmatter, patterns that lead somewhere, and size limits. Update the writing rules, the `game-documentation` skill and `tests/README.md` as the plan says. Waits for t3–t11 because the rules link to what those tasks write.

### t13: The instruction file is about 95 lines long, says what every session needs, and cannot grow back

Check the migration as a whole, then replace `CLAUDE.md` with the draft in `docs/plans/cmy6kycm3006vo32xi7nityas/claude-md-draft.md`, add the size check, and correct every test comment and document that cites `CLAUDE.md` for a rule that moved. Work through the steps of the plan in order: the old file is replaced only after all of it has a recorded home.

### t14: Personal settings and dead worktree links leave the project, and the long test guide also warns before it is read whole

Delete `.claude/settings.local.json` and the three `.claude/worktrees/` entries from the working tree and ignore both paths. Extend the hint of `tools/codegraph/claude_hook.py` to `tests/README.md`. The owner was asked in the plan to copy the settings file before pulling: repeat that in the final message.

### t15: A fresh session proves that the short file, the reminders and the skills load, and the epic closes with a report

In a fresh session check what is loaded at the start, that each rule loads when a matching file is read, and that the skills are found. An independent subagent looks up 20 old facts from the new `CLAUDE.md`. Repair what is missing. Then write the dossier in `docs/epics-done/cmy6kycm3006vo32xi7nityas/` and the *as built* section of the idea's `DECISIONS.md`.
