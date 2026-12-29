# Migration record: level layouts, their checks and level 1 (t9)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task. Phase numbers, task keys, plan section
numbers and owner-choice numbers inside a passage are history: the dossier `docs/epics-done/cmug256uq0059m52wv34kmb52/` has them.

## Levels are layouts

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 247 | **Assault levels are layouts | already there | assault_levels.md → How to draw a level |
| 247 | Every non-boss ship flies an authored | merged | assault_levels.md → How to draw a level; assault_routes.md → Cues and route actions |
| 247 | level time runs on physics ticks | already there | assault_levels.md → The level clock; assault_levels.md → The old path mover is gone |
| 247 | Level 1 plays from `level_1_layout.tscn` | already there | assault_levels.md → Level 1; assault_levels.md → The level clock |
| 247 | The bullets below are the per-task details. | history | A pointer inside the old file; quoted under *Kept here* |
| 247 | **The dock and the drawings were never seen | already there | assault_levels.md → Never seen by a person |

## Difficulty variants

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 248-251 | **Layout difficulty (Phase 16 t10a).** | already there | assault_levels.md → Difficulty variants |
| 251 | `SpawnEntryResource.seed_index` (the unmasked position) | merged | assault_levels.md → Difficulty variants |
| 252-253 | move. [assault.md] | already there | assault_levels.md → Difficulty variants |

## Layout scenes and the compiler

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 260 | **Levels are scenes (Phase 15 t7).** | already there | assault_levels.md → Layouts and the compiler |
| 260 | `LayoutCompiler.compile(layout, issues)` | already there | assault_levels.md → Layouts and the compiler |

## Layout lint

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 261 | **Layouts are checked by rules | already there | assault_levels.md → Layout lint |
| 261 | It reads enemy scenes only through `get_state()` | merged | assault_levels.md → Layout lint |

## The timeline dock

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 262 | **The editor timeline dock (Phase 15 t9).** | already there | assault_levels.md → The timeline dock |
| 262 | Every dock edit is one undo action | already there | assault_levels.md → The timeline dock; assault_levels.md → Previewing a difficulty |

## Level 1's patterns and the route templates

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 263 | **Level 1's §20 patterns (Phase 15 t21).** | merged | assault_levels.md → Level 1's §20 patterns |
| 264 | **Route templates (Phase 15 t19).** | merged | assault_levels.md → Route templates |

## Level 1 as a layout, and its gates

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 265 | **Level 1 as a layout (Phase 15 t20a).** | already there | assault_levels.md → Level 1 as a layout; assault_levels.md → Level 1 |
| 265 | 0 lint errors (379 L9, 39 L12 warnings) | already there | assault_levels.md → Level 1 as a layout |
| 265 | `LayoutLint` gained two bit-identical speed-ups | already there | assault_levels.md → L9's pre-reject |
| 265 | The one-time equivalence gate | already there | assault_levels.md → Level 1 as a layout |
| 442 | **Level 1 plays from its drawn layout | already there | assault_levels.md → Level 1 |
| 442 | No gate pins level 1's waves | merged | assault_levels.md → Level 1's gates since t20b |
| 442 | What replaced the retired gates: | already there | assault_levels.md → Level 1's gates since t20b; assault_levels.md → Layout lint |
| 442 | all through the `test_layout_lint.gd` sweep | merged | assault_levels.md → Layout lint |
| 442 | `tests/integration/test_layout_boss_tails.gd` | already there | assault_levels.md → Level 1's gates since t20b; assault_levels.md → The level director |
| 442 | Retired in t20b: `test_engagement_deadline.gd` | history | `docs/epics-done/cmug256uq0059m52wv34kmb52/` (its report names the row-by-row retirement map); assault.md lists the retired files too |
| 442 | The "no DURATION-section ship outlives | merged | assault_levels.md → Known gap; assault_levels.md → Level 1's gates since t20b |
| 442 | The fortress escort-fire test below | history | The numbering of the old file's own test list; quoted under *Kept here* |

## Kept here

History that no dossier has, quoted from the source:

- Line 247: "The bullets below are the per-task details."
- Line 442: "The fortress escort-fire test below is still numbered the twenty-first of the original list."

## Corrected on the way

- `assault_levels.md` → *Level 1's gates since t20b* said no gate pins level 1's waves, offsets or paths. Three tests pin parts of the level
  (`test_level1_patterns.gd`, `test_difficulty_layouts.gd`, `test_level1_laser_columns.gd`). The paragraph now says which.

## Names the `names` command still prints

| Name | Why |
|---|---|
| `LayoutCompiler.compile(layout, issues)` | line 260: written as `compile(layout, issues := [])` under `LayoutCompiler` |
| `LayoutCompiler.copies()` | line 262: written as `LayoutCompiler.copies(entry, base_time)` |
| `add_cue()` | line 262: written as `add_cue(spawn, t, action)` |
| `add_stop()` | line 262: written as `add_stop(spawn, point)` |
| `mirror()` | line 262: written as `mirror(spawn)` |
