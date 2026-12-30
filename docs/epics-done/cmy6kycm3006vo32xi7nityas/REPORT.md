# Claude Code harness and code standards — completion report

Phase 2 of the idea *Project Documentation & Development Standards Overhaul*. No game behaviour changed: no `.tscn`, `.tres` or game
`.gd` file was edited. The only `.gd` files touched are tests.

## What was built

| Task | What shipped | Commit |
|---|---|---|
| t1 | [docs/standards/gdscript.md](../../standards/gdscript.md) (14 numbered headings, Godot 4.6); the general rules left `PROJECT.md`; `check_migration.py` and the first record | `5b668895` |
| t14 | `.claude/settings.local.json` and `.claude/worktrees/` deleted and ignored; the read-in-part hint also covers `tests/README.md` | `e988c62c` |
| t2 | The `feature-workflow`, `game-documentation` and `pixel-art-generation` skills point to the coding standards; `CLAUDE.md` changes only for an instruction every session needs | `98b6c84c` |
| t3 | Projectiles, armour, difficulty, and *What a new enemy owes* in `tests/README.md` | `465d77bc` |
| t4 | Carrier and Heavy Gunship, into their `ENEMY.md` files and `assault.md` | `0ca4d5e1` |
| t5 | Bosses, destructible parts, capital wrecks | `20434f70` |
| t6 | Hazards, mines, beams, structures | `8f29db5b` |
| t7 | Jamming, EMP, the Hacker Frigate | `f5022910` |
| t8 | Enemy routes, cues, the level clock | `681c92d8` |
| t9 | Level layouts, their checks, level 1 | `d6661f6a` |
| t10 | Encounters, squad messages, the hub | `8b3f2006` |
| t11 | Tests; the guide no longer says that leaks pass the gate | `9c681bee` |
| t12 | Seven rules in [.claude/rules/](../../../.claude/rules/); the documentation check reads links in skills and rules, rule frontmatter, patterns and sizes | `5188b61f` |
| t13 | The new [CLAUDE.md](../../../CLAUDE.md) and its size limit in the check | `499f0d6a` |
| t15 | The closing check below, the repairs it led to, one correction to the coding standards, this dossier | this task's commit |

**Migration records.** Every one of the 611 lines of the old file has a row in one of
[eleven records](../../plans/cmy6kycm3006vo32xi7nityas/migration/): `code_rules`, `projectiles_enemy_duties`, `carrier_gunship`,
`bosses_wrecks`, `hazards_mines_beams`, `jamming`, `routes`, `layouts`, `encounters_hub`, `tests`, `entry_page`. The old file is
`git show 1142efbe:CLAUDE.md`.

| Fate | Rows |
|---|---|
| already there | 221 |
| merged | 118 |
| moved | 30 |
| stays | 19 |
| history | 15 |
| wrong | 6 |
| **Total** | **409** |

The six *wrong* statements, each with what is true in its record: enemies are not `enum` phases only; the grandparent is only the last
fallback of `BulletPool`; the suite covers every mode; the board commits and pushes; the Hacker Frigate's route ends at about 52.8 s,
not 58.30 s; a leaking suite does not pass the gate.

## Sizes

Lines and characters (Unicode characters, not bytes). *Before* is commit `1142efbe`.

| File | Lines before | Characters before | Lines after | Characters after |
|---|---|---|---|---|
| `CLAUDE.md` | 611 | 118,063 | 97 | 7,049 |
| `docs/architecture/PROJECT.md` | 672 | 78,942 | 468 | 59,555 |
| `docs/architecture/modules/assault.md` | 1,347 | 166,770 | 1,378 | 170,898 |
| `docs/architecture/modules/global.md` | 1,495 | 191,036 | 1,523 | 193,747 |
| `docs/architecture/modules/open_space.md` | 415 | 89,310 | 431 | 92,838 |
| `tests/README.md` | 1,569 | 214,384 | 1,664 | 223,246 |

New: `docs/standards/gdscript.md` (under 200 lines) and seven rule files (147 lines together).

## How it was verified

### Loaded at the start

A throwaway `claude -p "ok"` session (version 2.1.353) with an `InstructionsLoaded` hook in a settings file outside the repository. It
answered *Not logged in*; the hook ran. **One file was listed: `/workspaces/CLAUDE.md`, reason `session_start`. No rule.**

Control: the same run in a temporary copy of the project with one extra rule whose frontmatter is not closed listed `CLAUDE.md` **and** that
rule. So the hook does report a broken rule, and none of the seven is one.

### Rules load when a matching file is read

In the closing task's own session, one Read per rule. **All seven appeared.**

| Rule | File read |
|---|---|
| `gdscript.md` | `global/components/overheat_component.gd` |
| `scenes_resources.md` | `global/components/bubble_shield.tscn` |
| `tests.md` | `tests/helpers/save_sandbox.gd` |
| `enemies.md` | `global/boss/boss_phase.gd` |
| `projectiles_hazards.md` | `global/hazards/hull_reach.gd` |
| `levels.md` | `assault/layout/lint_issue.gd` |
| `open_space.md` | `open_space/systems/encounters/encounter_entry.gd` |

### Skills are found

The session's own list shows `feature-workflow`, `game-documentation`, `pixel-art-generation` and `pixellab`.

### Nothing was lost

`check_migration.py coverage` prints `coverage: ok`. Each `history` row was read again: none holds an instruction.

**First result of the independent lookup.** A subagent picked 20 facts from the old file, at least one from each of the ten areas, and
looked each up from the new `CLAUDE.md` in two steps (a page, then a heading): **9 found, 1 partly, 10 missed. None was lost and none
contradicted the old text**; the ten stood in a living document, but not where this reader looked. It had read the old file first, so its
choices were not fully blind.

| Fact (old line) | Why it was missed | Repair |
|---|---|---|
| The wiring test of `ShipTurnController` exists because the unit tests pass without the controller (75–79), *partly* | the reason was not written | completed in `open_space.md` 3.2.1 |
| Every brain stop calls `cancel_side_beams()` (129) | under *Weapons* | moved to *Side beam* of the Carrier |
| A row keeping a wreck inside a heavy hull disables the crusher (153–154) | only in `tests/README.md` | stated in `global.md` → *Hull crushing* and in the four heavy ships' test sections |
| A ship with mass sets `hazard_fine_drift` (162) | under *Hazards* | moved to *Enemy AI* |
| A beam brain overrides `on_emp_started()` (229) | under *Hazards* | moved to *Enemy AI* |
| Never name `EnemyMine` in `enemy_mine.gd` (195–196) | `CLAUDE.md` did not name `MINES.md` | `CLAUDE.md` names `MINES.md` and `BEAMS.md` |
| A hand-ticked drone test clears `collision_mask` (216) | `CLAUDE.md` did not send a test writer to `ENEMY.md` | `CLAUDE.md`: the element's page holds its test traps; read it before writing a test |
| A long Hacker movement row switches the pulse off (236) | under a section the reader did not open | *Test seams* moved under *Tests* |
| `laser_tender.gd` names neither `RouteFollower` nor `WaveManager` (483) | not on the Laser Tender's page | added to *On an Assault route* |
| Let the tick finish after awaiting a director wait (256) | inside a history note | moved to *House rules* |
| Assert the pooled bullet on `acquire()` (362) | under *Coverage today* | moved to *House rules* |

The lookup also showed that the standards' print rule read "more than once per frame"; it now says every frame or every hit. The migration
records follow the moved text, and `coverage` passes again.

**Second lookup, by a new subagent, on the repaired facts** (12 questions, because the Carrier fact was split in two): **10 found, 2
missed.** It looked for the crusher trap in the Carrier's *Tests* and for the Hacker pulse in *Test seams*. The crusher line was added to
the test sections of all four heavy ships, and *Test seams* now sits inside *Tests*, so that one sentence answers both. These two were
checked by reading the sections that reader had chosen, not by a third lookup. One of the ten (`EnemyMine`) was not blind: that reader
still had the old copy of the new file in its context and found `MINES.md` by searching, then saw the link in the file.

**So after repairs all 20 facts stand under the page and heading a lookup chose or `CLAUDE.md` names.** The nine found at first and the
ten of the second run were confirmed by an independent reader; the last two only by the author of the fix.

### Gate

`REPO=/workspaces bash /agent/verify.sh` on the finished tree: **`GATE PASS`**, 4,817 of 4,817 tests, 222.2 s of GUT time (limit 240 s),
the same count and time as before this task.

The documentation check (`tests/integration/test_docs_integrity.gd`) grew from 17 to 26 tests. It checks links and headings in living
documents, skills and rules; each rule's frontmatter and patterns; the rule limits (40 lines, 4,000 characters); and the limits of
`CLAUDE.md` (200 lines, 12,000 characters). It cannot tell whether a sentence is true, or whether a rule loads.

## Decisions and course changes

- **Plan review.** Round 1 was `CHANGES_REQUESTED` with two blocking findings: the migration check accepted an empty record, and the coding
  standards would have stated things the code contradicts. Round 2 was `APPROVED` with five minor findings
  ([4-review.md](../../plans/cmy6kycm3006vo32xi7nityas/4-review.md)).
- **A review finding was missed until closing.** Round 2 said that racers do not use `StateMachine`. The coding standards said they did,
  and that their states run on drawn frames. Racers use `RacerStateMachine`, ticked on the physics step by `RaceShip`. Sections 7 and 14
  are corrected.
- **The new `CLAUDE.md` differs from the draft** in four places: only spawn, formation and `WaveBuilder` offsets are design units (routes
  and layouts are view pixels); the documentation skill is also required for a reworked mechanic; an interactive session commits and pushes
  without asking; the code graph example names `--depth 2` for leaf classes.
- **The personal files left early** (second commit of the epic, not fourteenth). Nothing depended on the order.
- **Finding a fact is harder than keeping it.** The migration check proved that every passage has a home; the closing lookup showed that
  half of the sampled facts were not where a new session would look. Only a sample of 20 was tried, so other facts may stand under
  headings nobody would choose.
- **The gap a sample found.** The Heavy Gunship's `ENEMY.md` did not say that its shield is tuned in the config's `Defense` group. Added
  in t13.

## Numbers

| Value | From |
|---|---|
| `CLAUDE.md`: 200 lines, 12,000 characters | lines from Claude Code's guidance; characters are judgement |
| A rule: 40 lines, 4,000 characters | judgement |
| A migration row stands for at most 1,000 characters | the plan review |
| Code lines 100, comments 120 characters | Godot's style guide; the project's own comment width |
| A script past 500 lines is a signal to split | the project's own numbers; no outside source |

## Known gaps

- **A rule is only a reminder.** It loads on Read, Write and `cat` of one file. It does not load for `sed`, a search, the code graph or
  the Godot MCP.
- **Whether sessions work better with the short file is not measured.** Watch the next tasks.
  `git show 1142efbe:CLAUDE.md` brings back the old file, and the size check would then have to go.
- **The five new coding rules are advice.** Nothing checks them.

### Left for later phases

- **`PROJECT.md` → *Conventions*** still has 25 bullets about single systems, most of its 59,555 characters. The phase about shared systems
  moves them.
- **The module pages are long**: `assault.md` 171K, `global.md` 194K, `open_space.md` 93K characters, `tests/README.md` 223K. This epic grew
  them by 4.1K, 2.7K, 3.5K and 8.9K.
- **The code differs from the standards** where [section 14](../../standards/gdscript.md#14-where-the-code-differs-today) says.
- New element and system documents, and the final validation of the whole documentation system.
- [docs/discrepancies.md](../../discrepancies.md) holds the contradictions, among them the old "grandparent" wording in code comments.

## For the owner

- **The board's prompt** tells every task to read `CLAUDE.md` and `PROJECT.md` first. The first is loaded anyway, and the second is about
  60,000 characters. Proposed text:

  > `CLAUDE.md` is loaded by itself. Look things up in `docs/architecture/PROJECT.md`; do not read it whole.

- **A possible follow-up task:** type the last 30 or so untyped declarations and switch on Godot's warning for untyped declarations.
- **If you have not pulled since this epic:** pulling deletes your tracked `.claude/settings.local.json`. Copy it first, or print the last
  committed version with `git show 5b668895:.claude/settings.local.json`.

## Links

- Plan: [docs/plans/cmy6kycm3006vo32xi7nityas/](../../plans/cmy6kycm3006vo32xi7nityas/) — `3-plan.md`, `4-review.md`, `migration/`
- Decisions: [DECISIONS.md](../../ideas/cmy68ho4g00wxqs2ygi46oxq3/DECISIONS.md)
- [PRD.md](PRD.md), [SOURCES.md](SOURCES.md)
- Epic id: `cmy6kycm3006vo32xi7nityas`; commits `5b668895` to `499f0d6a`
