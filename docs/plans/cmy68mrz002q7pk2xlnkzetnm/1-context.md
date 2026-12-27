# Context: the documentation as it is today

Audit for phase 1 of the documentation overhaul, made on 2026-12-27 against `08bc4136`. The recommendations are in
[`2-research.md`](2-research.md). "Living docs" means every tracked `.md` except vendored (`addons/`), skills (`.claude/`) and
records (`docs/plans`, `docs/epics-done`, `docs/ideas`, `docs/superpowers`): 75 files, 1.94 MB.

**How it was checked.** Scripts compared every link, heading anchor, file path and backticked name in the living docs with the tree.
A second pass compared the non-enemy docs with the code, opening both sides of each contradiction. The enemy documents were *not*
re-read answer by answer: they were audited in the enemy rework's phases 17 and 20 and have their own gate. No game was run.

## 1. Modules and files involved

### 1.1 The documents

| Path | Size | What it is | Why it matters here |
|---|---|---|---|
| `CLAUDE.md` | 118 KB, 605 lines | Instructions, plus per-phase detail on nearly every enemy system | Loaded into every session. Phase 1 may only add pointers; the reduction is a later phase |
| `docs/architecture/PROJECT.md` | 79 KB | Architecture hub: module map, autoloads, 525 lines of conventions, list of doc locations | Today's real entry point. Links down; not an index of content |
| `docs/architecture/modules/{assault,global,open_space,infiltration,shell}.md` | 168, 191, 90, 14, 8 KB | One reference per module | The only home of weapons, pickups and most mechanics, as sections or table rows |
| `assault/scenes/enemies/<name>/ENEMY.md` | 25 files, 5–54 KB | Per-enemy reference; 3 of the 28 enemy directories are variants described in their base's file | The most complete and best kept set; gated |
| `assault/scenes/hazards/<name>/HAZARD.md` | 11 files | Per-hazard reference | Every hazard directory has one; no gate |
| `assault/scenes/structures/<name>/STRUCTURE.md` | 2 files | Turret group, laser fence | Complete; no gate |
| `assault/scenes/race/racers/<name>/RACER.md`, `race/track/RACE_HAZARDS.md` | 6 + 1 files | Race sub-mode | Complete but the most out of date (section 5) |
| `assault/scenes/projectiles/enemy_beams/BEAMS.md`, `enemy_ordnance/mines/MINES.md` | 2 files | Enemy weapon families | Beside their code; `MINES.md` has no link to it. Enemy rounds and rockets have no such file |
| `global/ship_modules/SHIP_MODULES.md` | 20 KB | All 15 player ship modules in one file | The only player-upgrade document |
| `docs/enemy-roster.md` | 76 KB | One row per enemy (*Roster at a glance*) and the `WaveBuilder` reference | The nearest thing to a content index; gated against every `ENEMY.md` |
| `docs/game-structure.md` | 8 KB | Game loop, zones, saves, *Known problems* | The best short overview of the game |
| `docs/scoring_guide.md`, `docs/assault-spawning-scoring-internals.md` | 8, 22 KB | The same system twice: rules for players, internals for developers | Already the design / implementation split the idea asks for |
| `docs/BULLET_POOL.md` | 20 KB | One component, with rationale | Partly stale |
| `docs/discovered-bugs.md` | 6 KB | Bug log; all four entries are fixed | Not a live discrepancy list, though its header reads like one |
| `tests/README.md` | 214 KB | How to write tests, plus a per-gate history | Out of scope except one entry for a new test |

### 1.2 Finished work that still looks current

| Path | State |
|---|---|
| `docs/race-improvements/00`–`05` | All five steps are built (one optional tolerance change was not), yet they still read as proposals |
| `docs/enemy-rework/current-enemies.md` (196 KB) | Snapshot from before the enemy rework, labelled historical |
| `assault/DEVELOPMENT_PLAN.md` | The original combat plan, labelled historical |
| `docs/superpowers/` (45 files) | Plans and specs from May–June 2026, unlabelled; 18 dead links |
| `docs/sniper-enemy.md`, `ProjectStructure.md` | Redirect stubs |
| `docs/plans/README.md` | Describes `STATUS.md` and `5-progress.md`, both dropped by the `feature-workflow` skill |
| `docs/epics-done/README.md` | Index lists 12 of 22 dossiers |

Records are large: `docs/plans` has 528 markdown files (9.6 MB), so searching `docs/` finds old plans before current facts.

### 1.3 Skills and Claude Code configuration

| Path | State |
|---|---|
| `.claude/skills/updating-project-docs/SKILL.md` | 5 KB, no supporting files. Update checklist and one template. Problems in 1.4 |
| `.claude/skills/feature-workflow/` | Requires `updating-project-docs` by name at the end of structural work |
| `.claude/skills/{pixel-art-generation,pixellab}/` | Art only |
| `.claude/settings.json` + `tools/codegraph/claude_hook.py` | Session hint for the code graph; warns when a file under `docs/architecture/` is opened whole. Moving that folder silences the warning |
| `.claude/rules/` | Does not exist |
| `.claude/settings.local.json`, `.claude/worktrees/*` | Tracked in git though personal or empty. For the harness phase, not this one |

### 1.4 What is wrong with the current documentation skill

- It only updates after a structural change: it cannot find gaps, keep an index, check links or separate decisions from proposals.
- Its template tells the writer to describe movement by `EnemyPathMover`. That class was deleted, and `test_enemy_docs.gd` **fails** any
  `ENEMY.md` naming it.
- It names `fang/RACER.md` as the format to copy. That file has none of the parts the enemy gate requires, and wrong numbers.
- It does not know `STRUCTURE.md`, `BEAMS.md`, `MINES.md`, the design checklist or the roster page.
- It says never to commit because the user handles all git; `CLAUDE.md` says to commit in an interactive session.

## 2. Coverage: what the game has and where it is documented

Counts come from the code's own lists where one exists. "Section" means part of a larger file.

| Category | Elements | Source of the list | Documented today |
|---|---|---|---|
| Enemies, including 2 bosses, static turrets and towers | 28 | directories under `assault/scenes/enemies/` with a `BaseEnemy` scene | 25 own files, 3 variants in their base's file |
| Hazards | 11 | directories under `assault/scenes/hazards/` | 11 own files |
| Structures (groups of parts) | 2 | directories under `assault/scenes/structures/` | 2 own files |
| Racers | 6 | directories under `assault/scenes/race/racers/` | 6 own files |
| Race track pieces | dash panel, finish line, wall, asteroid, laser, mine, obstacle | `assault/scenes/race/track/*.tscn` | one shared file; `obstacle.tscn` is in no document |
| Main weapons | 5: `default`, `sniper_shot`, `spread`, `gatling`, `mining_laser` | `UpgradeState.ALL_IDS` | **none**: named in passing, with no per-weapon behaviour or numbers |
| Sub-weapons | 2: `missile_barrage`, `homing_missile` | `SubWeaponResource.ALL_IDS` | a two-row table in `assault.md` |
| Enemy weapon families | rounds, beams, pulse ring, rockets, bombs and torpedo, mines, hijack pulse | `assault/scenes/projectiles/` | beams and mines: own file; the rest: sections |
| Ship modules | 15 | `ShipModuleState.SLOT_MODULES` | sections of `SHIP_MODULES.md` |
| Permanent upgrades | shield slots (1–5), boost charges (2–5) | `ShipProgressionState` | table rows |
| Pickups | 12 | `global/pickups/scenes/*.tscn` | rows of one table in `global.md` |
| Interactables | 1 (information log) | `global/interactables/scenes/` | section |
| Lore logs | 3 | `global/resources/logs/entries/` | section |
| Destinations and missions | 3 and 8 | `open_space/scenes/mission_select_hubs`, `mission_data` | sections; the race mission is missing from `open_space.md` §3.6 |
| Allies | 1 (`ally_fighter`) | `assault/scenes/allies/` | **no document** |
| Player ships / character | 3 (Assault, Open Space, Infiltration) | player scenes | sections |
| Gameplay systems | about 25 (list below) | no list in code | mostly sections of `global.md`, `assault.md`, `open_space.md` |

Candidate systems for the index: health, armour and shields; overheat; dash; Open Space flight and boost; weapon modes and unlocks;
weapon loadout; ship modules; progression and saves; pickups; scoring and combo; skill challenges; waves and level layouts; enemy
routes; difficulty; encounters; squads and messages; boss phases; destructible parts; hazards; wrecks and cover; ability jamming and EMP;
mission select and unlocking; race; dialog and cutscenes; lore and information logs; menus and settings; infiltration movement.

**No page lists this content.** `docs/enemy-roster.md` does it for enemies only. 13 of the 75 living docs have no markdown link from
another living doc: `CLAUDE.md` itself, the two art READMEs, the redirects and old plans above, `docs/discovered-bugs.md`,
and four current element docs: Bonus Drone, Big Asteroid, Small Asteroid and `MINES.md`.

### Status cases the labels must handle

| Case | Example |
|---|---|
| Built and in play | most of the roster |
| Built, placed nowhere | `hacker_disruptor`; `race/track/obstacle.tscn`; `infiltration/.../stairs.tscn` |
| Built, cannot be reached from the hub | the race sub-mode: the mission's `scene_path` is an absolute path on one computer |
| Prototype | Infiltration, called "an early prototype", with no exit |
| Approved design, partly built | weapon loadout (epic `cmukamteg00e9p52xi2fuoxrx`): catalogue and art shipped, `LoadoutState` does not exist yet |
| Placeholder content | Voeter K05M's four missions, described as "Stub Mission" |
| Proposed only | the new weapons that the loadout plan names as a later epic |

## 3. Existing code to reuse

| Path | What it gives us |
|---|---|
| `tests/integration/test_enemy_docs.gd` | The pattern to copy: every check returns messages, sweeps discover the roster, a synthetic failing case proves each check can fail. Has reusable shapes for table rows, sections, dead `res://` paths and dead test names |
| `docs/enemy-roster.md` → *Roster at a glance* | Existing one-row-per-enemy data. The index links to it instead of copying its columns |
| `tests/integration/test_weapon_unlock_sources.gd`, `test_module_unlock_sources.gd`, `test_sub_weapon_catalogue.gd` | How to enumerate weapons, modules and sub-weapons from code |
| `scripts/lib/` + `scripts/*.sh` | Where a helper script would live, if one is needed |
| `docs/game-structure.md` → *Known problems* | Four live problems, already written up; the index should link there |
| `.claude/skills/feature-workflow/` | Pattern for a skill with a `references/` folder |

## 4. Conventions that constrain this

- **`test_enemy_docs.gd` fixes the enemy format.** It requires `assault/scenes/enemies/<dir>/ENEMY.md`, the heading `## Design checklist
  (IDEAS §43)`, rows 1–17 with answers, `**Combat verb:** …?`, `**Known gaps:**`, `## Variants` for the three variants, and an identical
  verb in `docs/enemy-roster.md`. An enemy or boss template must contain these exact strings.
- **The gate is `/agent/verify.sh`, which is read-only here.** It runs import, boot and GUT. Only a GUT test can enforce a document rule.
- **GUT time.** The hard ceiling is 240 s. The last measurement was 221 s, against that phase's own target of 225 s. Output must stay
  under 1 MiB.
- **Code order of truth.** The code wins over documents; discrepancies are recorded, not silently resolved (idea, section 6).
- **`docs/plans/<epic id>/`, `docs/epics-done/`, `docs/ideas/` are the board's contract paths.** They cannot move.
- **Godot 4.6.** `project.godot` says `4.6` and the installed engine is 4.6.3. The idea says 4.5. This matters for the code-standards phase.
- **Do not put `.gdignore` in `docs/` without checking:** tests read `res://docs/enemy-roster.md`.

## 5. Discrepancies found

These are the first content for the discrepancy record. I re-checked the rows marked ✔ myself; the second pass confirmed the rest.
"Undecided" means the code may be the side that is wrong, so the owner must say.

### 5.1 The document is wrong

| Document | Says | Code |
|---|---|---|
| `racers/*/RACER.md` (all six) ✔ | 1 shield charge (Bogomol 2) | `permanent_charges = 10` in all six scenes; possibly a left-over test value, so **undecided** |
| `racers/fang/RACER.md:58` ✔ | `fire_cd` 0.7 | 1.4; the 20 s / 10 s lunge gate is not described |
| `racers/isac/RACER.md:73,101` | fire interval 0.12, about 33 DPS | 0.25, and only at a ship lined up ahead |
| `racers/booster_gold/RACER.md:112,136` | `fire_cd` 0.5, dash cooldown 7 | 1.0 ✔ and 12, first dash after 25 s |
| `racers/booster_gold/RACER.md:16` | lowest decay (16) | Isac has 14 |
| `racers/bogomol/RACER.md:63` ✔ | uses `track_y_for_screen_y` | no such function |
| `race/track/RACE_HAZARDS.md:8` | speed effects still to come | `SpeedStreaks` is in the race level |
| `docs/scoring_guide.md:19,21` ✔ | Sniper 60, Gunship 200 | 50, 300; most of the reworked roster is missing |
| `docs/scoring_guide.md:39,101,174` | ×6.0 at kill 50; 3 s to hit a Bonus Drone; Moon Base needs level 1 | ×5.9; about 1.2 s; needs mission 2 plus the score |
| `docs/assault-spawning-scoring-internals.md:372` | both skill popups are large | the partial one is not |
| `docs/BULLET_POOL.md:37,242,266,303` ✔ | the container is the grandparent; an injectable one is deferred | export, then group ancestor, then grandparent |
| `docs/BULLET_POOL.md:72,84,96` | speed resets to 250; rounds end on `screen_exited`; guard is `_idle.has` | authored speed; `ProjectileLifetime`; `not _active.has` |
| `SHIP_MODULES.md:187` ✔ | EMP Blast disables every enemy that is not immune | ships that answer `answers_emp()` get `apply_emp()` and stay solid |
| `SHIP_MODULES.md:52,243` | warp and overclock flags are on `PlayerBase`; Plasma Nova hits what is on screen | on each ship; map-wide, and enemy parts |
| `hazards/big_asteroid/HAZARD.md:3` | shards are faster | half speed |
| `infiltration.md:16,91,121` | placeholder folders; dash effect gate; level contents | folders gone; the function is never called ✔; `LogRecord` missing |
| `open_space.md:159,388,401` | shield default; both planets set a background; reads nothing from `EventBus` | `bind_progression = true` ✔; only Edelia; `EncounterDirector` connects two signals |
| `global.md:1261,1330` ✔ | 10 pickups; `ShipConfig` is the base of ten configs | 12; 27 |
| `global.md:1263,1295`, `infiltration.md:18` ✔ | layer `environemnt_player` | `environment_player` |
| `global.md:1275,1309` ✔ | link to `../open_space.md` | broken; the only two broken links in the living docs |
| `PROJECT.md` (*Related docs*) ✔ | GUT needs two patches | three |
| `game-structure.md:52` | "homing and warhead rockets" | now named Homing Missile and Missiles Barrage |
| `game-structure.md` → *Persistence* | shield slots and camera motion are not listed | both are saved |

### 5.2 Undecided: possibly a bug in the game

| Where | What does not match |
|---|---|
| `score_tracker.gd:304,328` ✔ | Looks up group `players`; the group is `player`. The survival and skill popups cannot appear beside the player as intended |
| `score_tracker.gd` wave −1 | The internals doc says splits never pay a wave bonus; the code builds a tally that could pay one |
| Final Resort ✔ | Menu text promises HP back; the code restores the *lower* of saved and current HP |
| Shield Overload ✔ | Said to clear projectiles and push enemies away. Nothing joins its bullet groups and no enemy has `apply_knockback()` |
| Boost Drive ✔ | Menu text says 0.4 s; its document (0.55 s) follows the code |
| `First Cup` ✔ | Uses `mission_number = 1`, the same as Edelia's Orbit, so the two share a stored result |

Not confirmed: whether `RaceAsteroid` still hurts by contact, and the scoring guide's example totals. Also seen: seven or more code
comments still name the deleted `EnemyPathMover` (comments only; changing code is outside this phase).

### 5.3 What the pattern shows

- **A gated document stays closer to the code.** The name scan of all 25 `ENEMY.md` files found only slips: three route-action scripts
  called by a class name they do not have, and `spin_rate` for `beam_spin_rate`. The racers, which have the same kind of file but no gate,
  are wrong in all six. (The scan checks names only, not whether each `ENEMY.md` statement is true.)
- **File dates do not find stale docs.** No `RACER.md` is older than its code in git, yet all are wrong. Only two docs are behind by date
  (`laser_emitter`, `power_source`), by one commit each.
- **Copied numbers are what goes wrong.** Most rows above are a value typed into prose.

## 6. Duplication and organisation

- Verbatim copying is low (3 % of `CLAUDE.md` is also in `PROJECT.md`). The duplication is **paraphrase**: the ownership rule for
  persistent projectiles is explained in 12 living docs and `answers_emp()` in 10.
- `CLAUDE.md` and the module docs are organised by *when* something was built: `CLAUDE.md` has 130 phase references and 158 task ids,
  `assault.md` 136 and 175. A reader has to know the project's history to find a fact.
- Ship modules, pickups, weapons and systems have no predictable place. The naming mixes `ENEMY.md`, `BULLET_POOL.md`,
  `scoring_guide.md` and `enemy-roster.md`.
- Design and implementation are mixed in most element docs. Only scoring keeps them apart.

## 7. Dependencies and blast radius

| If this changes | What else must change |
|---|---|
| `ENEMY.md` files move | `test_enemy_docs.gd` (paths and variants), 15 `.gd` files that name the file, 38 living docs, and 223 record files that would keep old paths |
| `HAZARD.md` / `RACER.md` / `STRUCTURE.md` move | 14 / 11 / 5 living docs, 2 code files, 42 records |
| `docs/enemy-roster.md` moves | the gate's constant, `CLAUDE.md`, the skill, 11 `ENEMY.md` files |
| The skill is renamed | `CLAUDE.md`, `feature-workflow/SKILL.md`, `PROJECT.md`, `SHIP_MODULES.md`; the weapon-loadout plan already tells its tasks to run `updating-project-docs` |
| `docs/architecture/` moves | the codegraph hook, `CLAUDE.md`, most living docs |
| Any new GUT file | `test_suite_integrity.gd` covers it; add an entry in `tests/README.md` |

**Another epic is running.** Weapon loadout has built two of its six tasks. The rest will add `LoadoutState`, change the ship menu and edit
`assault.md`, `global.md`, `PROJECT.md` and `CLAUDE.md`. Index rows for weapons must be read from the code when they are written.

## 8. Risks, edge cases, testing requirements

See `2-research.md` sections 7 and 8.
