# Context: the harness and the code rules as they are today

Audit for phase 2 of the documentation overhaul, made on 2026-12-28 against `1142efbe`. Recommendations are in
[`2-research.md`](2-research.md). "Living documents" means every tracked `.md` except `addons/`, `.claude/` and the records
(`docs/plans`, `docs/epics-done`, `docs/ideas`, `docs/superpowers`).

**How it was checked.** Scripts measured `CLAUDE.md`, `PROJECT.md` and all 455 game scripts (everything outside `addons/` and `tests/`).
The script counts use text patterns, not a parser, so treat them as close, not exact. Rule loading was tried in a running session with
temporary files, which are removed again. No test suite was run and no game was played.

## 1. Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `CLAUDE.md` | 611 lines, 118,063 characters; one line is 6,538 characters long | Loaded into every session. To be reduced |
| `docs/architecture/PROJECT.md` | 79 KB; *Conventions* is 46 bullets and 68 KB of it | Its general code rules move to the new standards |
| `docs/architecture/modules/*.md` | `global` 193 KB, `assault` 168 KB, `open_space` 90 KB, `infiltration`, `shell` | Main destination of the moved system facts. Already long |
| `assault/scenes/enemies/*/ENEMY.md` and the other element documents | 5–54 KB each | Destination of the moved element facts |
| `tests/README.md` | 216 KB; *Gate time* alone runs from line 390 to 1072 | Destination of the moved test facts |
| `docs/standards/documentation.md` | Writing rules; its first table fixes the home of each kind of fact | Names `PROJECT.md` as the home of code conventions; that row changes |
| `.claude/skills/feature-workflow/` | Router, and `references/epic-prep.md` | Tells preparation runs to read all of `CLAUDE.md` and `PROJECT.md`; its reviewer prompt cites "a convention in `CLAUDE.md`" |
| `.claude/skills/game-documentation/SKILL.md` | Documentation steps | Step 8 allows a `CLAUDE.md` change for any "key convention" |
| `.claude/skills/{pixel-art-generation,pixellab}/` | Art | The first already holds everything the art section of `CLAUDE.md` says, and cites it once |
| `.claude/settings.json`, `tools/codegraph/claude_hook.py` | Session hint for the code graph; blocks `graphify update`; warns when a file in `docs/architecture/` is opened whole | Already delivers most of the *Code graph* section of `CLAUDE.md` at session start |
| `.claude/rules/` | Does not exist | New |
| `.claude/settings.local.json`, `.claude/worktrees/*` | Tracked personal files | Section 6 |
| `tests/integration/test_docs_integrity.gd` | Link, heading and index check, about 0.9 s | To be extended |
| `/agent/verify.sh` | The gate. `/agent` is mounted read-only | Only a GUT test can enforce a harness rule |

## 2. What is in `CLAUDE.md`

| Part | Lines | Characters | Share |
|---|---|---|---|
| Title, module table, code graph | 43 | 2,788 | 2 % |
| General code conventions, plus one long paragraph about bosses | 45 | 6,888 | 6 % |
| Projectile ownership and armour | 27 | 3,064 | 3 % |
| Heavy ships, bosses, wrecks | 63 | 22,208 | 19 % |
| Hazards, mines, beams, structures, jamming and EMP | 68 | 17,630 | 15 % |
| Level layouts and routes | 19 | 13,061 | 11 % |
| Encounters and squad messages | 6 | 9,832 | 8 % |
| What a new enemy owes | 13 | 1,650 | 1 % |
| Tests (the last quarter is really about routes) | 236 | 34,524 | 29 % |
| Resource UIDs and git | 26 | 2,021 | 2 % |
| Where things live; art, workflow and documentation duties | 65 | 4,397 | 4 % |

About 12 KB of the file is what an agent needs before it starts. The rest is detail about one system, one enemy or one test.

### 2.1 How much is already written elsewhere

A script took the 1,576 backticked names in `CLAUDE.md`, counted per paragraph. **93 % also occur in a living document**, and most of the 114
that do not differ only in spelling (`HeavyGunship.armed_mount(part)` against `armed_mount()`).

A shared name does not prove a shared fact, so I also searched for about 35 single facts, mostly traps. Nearly all have a home. These do not:

| Fact | Where it is today | Natural home |
|---|---|---|
| A test row that keeps a wreck inside a heavy hull must free or disable its `HullCrusher` | only `CLAUDE.md` | `global.md`, or the *Tests* part of the heavy ships' documents |
| Hand-ticked movement rows of `test_space_fortress.gd` spawn through `_mover_spawn` | `CLAUDE.md`, the test | `space_fortress/ENEMY.md` |
| A test that counts random draws runs the Missile Corvette's start-up draws first | `CLAUDE.md`, comments in `test_missile_corvette.gd` | `missile_corvette/ENEMY.md` |
| A new spawner of ships with brains is listed in `SEEDED` or `EXEMPT` | `CLAUDE.md`, `test_assault_determinism.gd` | `assault.md` |
| A new difficulty-only spawn goes last in its wave. `assault.md` explains the seeds but does not give the instruction | `CLAUDE.md`, `test_difficulty_layouts.gd` | `assault.md` → *Difficulty variants* |

**The list is not complete.** It proves that such facts exist, so the migration must check paragraph by paragraph and cannot assume that
"it is in `assault.md` anyway".

### 2.2 The likely homes, by size

For each paragraph, the document that already shares most of its names:

| Document | Characters |
|---|---|
| `assault.md` | 40,400 |
| `tests/README.md` | 21,200 |
| `global.md` | 16,300 |
| `PROJECT.md` | 9,300 |
| `carrier/ENEMY.md` | 7,100 |
| `open_space.md` | 4,900 |
| `heavy_gunship/ENEMY.md` | 4,200 |
| ten others, each | under 2,800 |

This is a guide to where to look first, not an assignment.

## 3. What is in `PROJECT.md` → *Conventions*

46 bullets of two kinds:

- **About 20 are general code rules**, about 19 KB: engine; composition; configs; one writer of motion, of the mouse and of a transform; physics
  clock; finding the mode; collision layers; state machines; signal arity; logging; coordinates; a source for unlockable content; projectile
  ownership; testing; waiting in coroutines; resource UIDs; editor-callable code; git. The testing bullet is 6.6 KB, mostly a list of tests that
  `tests/README.md` also describes.
- **The other 26, about 49 KB, describe one system each** (levels, encounters, squads, rockets, shields, large enemies, hazards, mines, energy
  weapons, jamming). Most end with "Details:" and a link to the module document.

Links that depend on the heading: `game-reference.md` and `standards/documentation.md` link to `PROJECT.md#conventions`, and `MINES.md` names a
bullet in it.

## 4. Existing material the standards can use

| Path | What it gives us |
|---|---|
| `global.md` → *Integration recipes* | How to wire every shared component. The standards link to it and do not repeat it |
| `test_signal_emit_arity.gd` | Gate: a signal is declared as it is emitted |
| `test_enemy_mover_single_writer.gd`, `test_ship_rotation_single_writer.gd` | Gate: one writer of motion |
| `test_collision_layer_names.gd` | Gate: every collision layer has a name and a constant |
| `test_config_instance_isolation.gd` | Gate: private and flat configs |
| `test_project_load_integrity.gd` | Gate: every script and scene loads with no error **or warning** logged |
| `test_player_bullet_lifetime.gd`, `test_bullet_pool.gd` | Gate: one owner per projectile |
| `test_resource_uid_integrity.gd` | Gate: UIDs |
| `test_no_rails.gd`, `test_level_clock.gd` | Gates: removed movement classes, the level clock |
| `standards/documentation.md` | The model for a rules page: 164 lines, tables, no history |

## 5. What the code really looks like

455 game scripts, 66,359 lines, median 72 lines.

| Topic | Measured | Meaning for the standards |
|---|---|---|
| Static typing | 7 of 4,370 functions have no return type; 11 of 3,572 parameters and 12 of 9,274 variables have no type | Full typing is already the convention. State it as a rule |
| Typed collections | 484 lines use `Array[…]`, 156 a plain `Array`. A plain `Dictionary` appears on 282 lines | Rule for new code; name the difference |
| Class names | 411 scripts have `class_name`; 396 put it before `extends`; 21 file names do not match the class | Godot's order and naming. No renaming in this phase |
| Doc comments | about 380 scripts | Existing habit; keep it |
| Script size | 57 over 300 lines, 30 over 500, 5 over 1,000. The largest is `fighter_brain.gd` with 2,360 | Real monoliths, nearly all enemy brains |
| Function size | 41 over 50 lines, none over 100 | Good; a limit is realistic |
| Line length | 1,162 lines over 100 characters, 140 over 130 | Godot says 100. The project does not follow it |
| Godot style | 8 uses of `!`, `&&` or `\|\|`; 14 one-line `if`; 5 signals connected by name string | Rare slips; the rules match the practice |
| Upward access | one `get_parent().get_parent()`, no `/root/` path, no `$".."` | Coupling through the tree is already avoided |
| Asking by method (`has_method`) | 128 lines | The project's deliberate replacement for shared interfaces; needs a written rule |
| `global/` using mode code | 20 scripts in `global/` name a class or path from `assault/` or `open_space/` | `global/` is meant to be shared. No document states this direction or its exceptions |
| `create_timer()` | 19 uses | Allowed for effects; not for level time or waits that can be abandoned |
| Project history in comments | about 600 comment mentions of a phase | New comments should say why, not when |

`project.godot` has no GDScript warning settings, so Godot's defaults apply and untyped code gives no warning.

## 6. Tracked personal files

- **`.claude/settings.local.json`**: 60 permissions from one Windows machine, with its user folder and an old project path. Claude Code's
  documentation says this file stays out of commits. AI-Kanban runs skip permission checks, so they do not need it.
- **`.claude/worktrees/`**: three empty folders stored as links to commits, with no `.gitmodules`. `git submodule status` fails because of them.
  Two of the three commits are not in this repository.

## 7. Who cites `CLAUDE.md`

| Where | Mentions | Action |
|---|---|---|
| Test scripts | 11 comments in 11 files; 6 say "`CLAUDE.md` config rule" | Point to the standards |
| `tests/README.md` | 1, "the `CLAUDE.md` convention" for configs | Point to the standards |
| `test_docs_integrity.gd` | 1, checks that `CLAUDE.md` is swept | Keep |
| `feature-workflow`, `game-documentation`, `pixel-art-generation` | 4, 3, 1 | Rewrite where the rule moved |
| `PROJECT.md` | 3. Line 4 says `CLAUDE.md` is derived from it | Rewrite |
| `docs/enemy-rework/current-enemies.md`, 263 record files | history | Leave |

No game script, scene or helper script cites it.

## 8. Contradictions found

To be recorded or fixed in this phase. I opened both sides of each.

| Text | It says | True today |
|---|---|---|
| `CLAUDE.md`, `PROJECT.md` (*Timers inside coroutines*), `tests/README.md` (near line 385), the header of `check-test-leaks.sh` | The gate passes when the test run leaks objects | `/agent/verify.sh` step 3 fails on a leak. `tests/README.md` says so itself further down |
| `CLAUDE.md` → git | In a board run the harness commits and *the owner pushes* | The run prompt says the harness commits **and pushes** |
| `CLAUDE.md`, `PROJECT.md` → module table | The tests cover "the autoloads and `global/`" | 265 test files cover every mode |
| `PROJECT.md` line 4 | `CLAUDE.md` is derived from `PROJECT.md` | It holds facts that `PROJECT.md` lacks |
| `CLAUDE.md` → *State machines* | Simpler enemies use phases inside the script | Enemies use a brain and a mover, or phases (`PROJECT.md`) |

## 9. Dependencies and blast radius

- **Every later session reads the result.** A mistake here affects every task on the board, not one feature.
- **The weapon-loadout epic** has three tasks left (t3, t4, t5). Its plan does not mention `CLAUDE.md`. Its tasks finish with the
  `game-documentation` skill, which can lead them to edit `CLAUDE.md`, `PROJECT.md`, `global.md` and `assault.md` while this phase moves text there.
- **The board's own prompt** tells every task to read `CLAUDE.md` and `PROJECT.md` first. It is not in the repository, so only the owner can change it.
- **The enemy documents have a gate** (`test_enemy_docs.gd`). Moved text must not name a deleted class or a missing test.
- **The code-graph hook** warns only for `docs/architecture/`. `tests/README.md` is larger and gets no warning.
- **GUT time** was 221 s against the 240 s limit at the end of phase 1.

## 10. Risks, tests and open questions

See `2-research.md`, sections 7, 8 and 9.
