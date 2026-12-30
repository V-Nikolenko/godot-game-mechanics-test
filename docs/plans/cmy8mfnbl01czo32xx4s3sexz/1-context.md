# Context — phase 4: combat content documents on the standards

Research for epic `cmy8mfnbl01czo32xx4s3sexz` (phase 4 of the documentation overhaul, idea `cmy68ho4g00wxqs2ygi46oxq3`). Read on
2026-12-29 at commit `dcde76d7`. The detailed audits are in `audit/`:

| Audit | What it holds |
|---|---|
| [audit/metrics.md](audit/metrics.md) | size, headings, history and plan pointers of all 47 element and family documents |
| [audit/enemies_a.md](audit/enemies_a.md) | the bosses, the Carrier, the Heavy Gunship, the Bomber, the stationary enemies, the Bonus and Salvage Drones; bombs and torpedo |
| [audit/enemies_b.md](audit/enemies_b.md) | the thirteen other enemy ships; the hijack pulse |
| [audit/others.md](audit/others.md) | racers, track pieces, hazards, structures, beams, mines, the Ally Fighter, the earlier phases' checks, index rows |

This phase changes documents only. No scene, resource, value or art changes; in code only the comments a discrepancy row names.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/*/ENEMY.md` (25) | one document per enemy; variants `hacker_disruptor`, `sector_jammer`, `pulsed_jammer` live in their base's *Variants* | converted in place; 568 KB together, 5–56 KB each (Carrier 56 KB, Dreadnought 53 KB, Space Fortress 43 KB) |
| `assault/scenes/hazards/*/HAZARD.md` (11) | hazard documents; `big_asteroid` is already converted (phase 1) | ten converted, `big_asteroid` only link-checked |
| `assault/scenes/structures/{laser_fence,turret_group}/STRUCTURE.md` | structure documents | converted |
| `assault/scenes/race/racers/*/RACER.md` (6) | racer documents, all in one old shape | converted; three hold wrong values (rows exist) |
| `assault/scenes/race/track/RACE_HAZARDS.md` | the shared page of race track pieces | converted; finish line, track obstacle and track mine added |
| `assault/scenes/projectiles/enemy_beams/BEAMS.md`, `enemy_ordnance/mines/MINES.md` | enemy weapon families | converted |
| `assault/scenes/projectiles/enemy_bullet/ROUNDS.md`, `enemy_rockets/ROCKETS.md` | families written in phase 3 | links and the Design/Stats border only |
| `assault/scenes/projectiles/enemy_ordnance/` (`gravity_bomb.tscn`, `pursuit_bomb.tscn`, `energy_torpedo.tscn`, `mine.tscn`, `enemy_ordnance.gd`, `enemy_ordnance_scenes.gd`) | bombs, torpedo and the scene table | new family page beside them |
| `assault/scenes/allies/ally_fighter/` | `AllyFighter`, `AllyFighterConfig`, `ally_config.tres` | new `ALLY.md` |
| `docs/game/systems/*.md` (17 pages) | the shared rules the element documents must link to | targets of the links; a fact missing there is added there, not repeated |
| `docs/game-reference.md` | the index; 62 rows in the nine sections of this phase | links, statuses, sentences; 3 *not documented yet* rows filled |
| `docs/enemy-roster.md` (68 KB) | overview, *Roster at a glance* (gated), *First-pass roster (IDEAS §36)* (gated), per-enemy spawn sections, quick rules | per-enemy parts cut where they repeat the element documents |
| `docs/standards/documentation.md` | writing rules; §2 homes, §3 shape, §11 template table | §2 rows for allies and families settled; §11 gains four templates |
| `docs/standards/templates/` | seven templates; none for racer, track piece, ally, enemy weapon family | four new templates |
| `docs/discrepancies.md` | 24 *document wrong*, 30 *Undecided*, 3 *Waiting for the weapon rework* | nine rows of this phase are resolved; 13 new candidates (2-research §D) are fixed or added as rows |
| `tests/integration/test_enemy_docs.gd` | the enemy gate: 17-row checklist under `## Design checklist (IDEAS §43)`, *Variants*, stale names and paths, roster verbs, `## First-pass roster (IDEAS §36)` with 13 rows | the two history headings may be renamed only in step with this test |
| `tests/integration/test_docs_integrity.gd` (29 tests) | links and anchors of all living documents, index rows against the code, status of a row against its page, system rows, sizes | gains only cheap checks; its status comparison switches on for every page that gets a status line |
| `docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py`, `docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py`, `pointers.py` | the earlier phases' record checks (not in the gate) | both must stay `ok`; 664 record rows have their home in documents of this phase |
| `.claude/rules/{enemies,projectiles_hazards,tests}.md`, `.claude/skills/game-documentation/SKILL.md`, `docs/README.md`, `tests/README.md` | entry points that name the element documents | updated where a home or heading changes (`BEAMS.md#the-owner-contract`, `tests/README.md:342,1231,1238,1288`) |

## Existing code and tools to reuse

| Path | What it gives us |
|---|---|
| `docs/standards/templates/enemy.md`, `boss.md`, `structure_hazard.md` | the target shapes for 25 + 12 documents; the enemy template already passes the enemy gate (`test_the_enemy_template_satisfies_the_enemy_gate`). `boss.md` lacks the gate's checklist and verb, which every `ENEMY.md` needs (2-research S12) |
| `ROUNDS.md`, `ROCKETS.md`, `big_asteroid/HAZARD.md`, the 17 system pages | converted examples the owner accepted: the enemy weapon family template is taken from the first two |
| `docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py` | sentence-level "what is gone and where did it go" check against a source commit; its record format (`| Page | Line | Begins with | Fate | Home |`, fates `merged/duplicate/wrong/history`, lists *Dropped/Corrected/Not confirmed*) is the phase 3 way the scope asks for. A copy with `SOURCE` = this phase's start commit and `PAGES` = the 47 documents + roster gives this phase its own check |
| `docs/plans/cmy7e55mf00izo32xr8unk4rf/pointers.py` | lists `page.md → *Place*` prose pointers the link test cannot see (53 today, 9 into element documents) |
| `/tmp/p4/racer_check.py` (research, throw-away; 25 lines) | compares every documented export with the `@export` defaults of the state scripts; the same idea works for enemy configs (`.tres` over `.gd`) |
| `/tmp/p4/cm_sim.py` (research, throw-away) | `check_move.py` with the documents of this phase treated as gone: measured the rows and sentences that depend on them |
| `tools/codegraph/q explain|outline|def` | the truth check of each statement (configs, exports, who uses a scene) |
| `test_docs_integrity.gd` `_row_messages()` (lines 360–393) | the status comparison of a row with its page; a cheap extension can compare rows that link an anchor too |

## Conventions that constrain this

- **Shape** (`documentation.md` §3): `# Name — role`, `**Status:**`, two sentences, `**Concepts:**`, `**On this page:**` over 100 lines,
  `## Design` (no class, file or node names), `## Stats` (`Property | Value | Setting`; the only place with numbers), `## Implementation`,
  `## Proposals`. No history in element documents or headings. Undecided: a line starting `> **Undecided:** `.
- **Enemy gate headings stay** unless renamed in step with `test_enemy_docs.gd` (scope item 1): `## Design checklist (IDEAS §43)`
  with `**Combat verb:** …?`, rows 1–17 and `**Known gaps:**`; `## Variants` with `` `<dir>` `` and `Its question is "…?"`;
  no `res://` path, `tests/…gd` path or `test_*.gd` name that does not exist; none of the deleted names (`EnemyPathMover`, `.move(`, …).
- **Borders** (phase 3): who can hit whom only on `projectiles.md`; light colours only on `attack_warnings.md`; difficulty factors only on
  `difficulty.md`; leash, search, return home and hub numbers per difficulty only on `encounters.md`; points only on `scoring.md`. An
  element's own values, traps and tests stay in its document; the code of shared components stays in the module pages.
- **Weapons** (owner, 2026-12-28): described as they work now; odd points go under *Waiting for the weapon rework*, never *Undecided*.
- **Records** (phase 3): every removed sentence has a row with its fate and a home that exists; a home is `page → beginning of a heading`.
- **Gate time**: GUT at about 223.5 of 240 s; new checks must read files only (no scene instancing).
- **Status labels** exactly four; racers and track pieces `Implemented — the race cannot be opened from the hub`; Hacker Disruptor and the
  track obstacle `Implemented — placed nowhere`.
- Prep and implementation stay on `agent/auto-dev`; the board commits.

## Dependencies and blast radius

- **Links into the documents.** Live anchored links that break when history leaves a heading or a heading changes: 6 into
  `RACE_HAZARDS.md`, 2 into `BEAMS.md` (one in `.claude/rules/projectiles_hazards.md`), 1 into Bogomol, and 4 into the enemy documents
  (`destructible_parts.md` 148–151 → `#parts-modules-enemymodules-modularhull-beside-them` of the Carrier, the Dreadnought, the Fortress
  and the Gunship). The 4 links to `jamming_structure/ENEMY.md#variants` and the one to `hacker_frigate/ENEMY.md#variants` survive,
  because the gate keeps `## Variants`. Five prose pointers name enemy headings that change; the gate does not check them, `pointers.py`
  does. `test_docs_integrity.gd` fails on each, so every task fixes its own inbound links in the same change.
- **Earlier records.** 147 rows of phase 2 and 517 of phase 3 name a heading of these documents as their home; 82 sentences of the old
  module text survive only word for word in `RACE_HAZARDS.md` (51, task t22) and the roster (31, t18 and t9). A changed heading or a
  reworded sentence makes `check_migration.py coverage` or `check_move.py all` fail. The prefix match lets a trailing history tag go
  without harm; a fact moved under a new heading needs its home rewritten.
- **The enemy gate** reads every `ENEMY.md`, the roster and the template. Renaming `(IDEAS §43)` touches the test constant, 25 documents,
  the template, `test_docs_integrity.gd` (template test) and the skill in one task; `(IDEAS §36)` touches the test, its synthetic table
  header `| §36 entry | Scene |` and the roster.
- **The index status check** switches on for every page that gets a `**Status:**` line and is linked without `#`; a wrong label fails the gate.
- **System pages** receive a fact when an element document holds a shared rule the page lacks; that changes pages phase 3 wrote (and their
  one-row-per-page index check is unaffected).
- **Discrepancy rows** about these documents are removed when fixed; `race_participant.gd`'s `cruise_factor` comment (row) and possibly
  `isac_prowl_state.gd`'s header comment (named inside the Isac row) are the only code lines that may change.

## Risks, edge cases, testing requirements

- **Losing knowledge.** 568 KB of enemy text shrinks; much of it is code detail and test traps that belong in *Implementation* or `tests/README.md`.
  A record per task, checked by a phase-4 copy of `check_move.py`, is the guard; the phase 3 checks must stay ok too.
- **Wrong facts copied forward.** The truth checks of the audits found wrong values in racers (known) and new candidates in enemies (see the
  enemy audits). Phase 3's truth check found 1 in 25 rules wrong; each conversion must check its Stats table against configs.
- **Gate fragility.** A `res://` path or a `test_*.gd` name written in an `ENEMY.md` is checked for existence; a dead name fails.
- **Large documents.** The Carrier, Dreadnought and Space Fortress pages are 43–56 KB; one task each is the most a session can convert and check.
- **Headless only.** Nothing is played; the converted pages cannot be checked against what the player sees.
- **Tests to add** (cheap, file reads only): no `docs/plans/` or `docs/epics-done/` path and no *Build state* in an element or family
  document; no history pattern (`Phase \d`, `IDEAS §`, `\bt\d+\b` in parentheses, `plan §`) in their headings; every element document
  opens with a status line; rows that link an anchor compare their status too; every index row of the nine sections links a page.
  Each needs a synthetic failing case, as the existing checks have.

## Open questions for the plan

Each question has the research's recommendation; the reasons are in [2-research.md](2-research.md).

1. Rename `## Design checklist (IDEAS §43)` and `## First-pass roster (IDEAS §36)`, or keep them? The scope allows renaming in step
   with the test. **Recommended:** rename both in one small task (approach C1).
2. Hijack pulse: its own family page, or a section of `hacker_frigate/ENEMY.md`? **Recommended:** a section. It has one firer, and its
   player-side rule is already on `jamming_and_emp.md`. Both enemy audits agree (2-research §D).
3. Name and folder of the bombs and torpedo page? **Recommended:** `enemy_ordnance/BOMBS.md`. In the code the torpedo is a
   `PURSUIT_BOMB`. `mines/MINES.md` stays a child folder.
4. Does the Isac row's mention of the `isac_prowl_state.gd` header comment allow changing that comment? **Recommended:** yes, because
   the row names it (S6).
5. How do the earlier records stay ok? Rewrite their *Home* cells, as phase 3 did for phase 2, and add rows to the t22/t18/t9 records,
   or keep those 82 sentences word for word? **Recommended:** rewrite the homes and add rows (E1).
6. Where does the track mine live? **Recommended:** `RACE_HAZARDS.md`, because track pieces share one page. Bogomol links to it.
7. Does the roster keep its per-enemy *Builder* and example blocks (the spawning guide) and lose only the *Movement*, *Shoots* and
   *Score* prose? **Recommended:** yes. The scope keeps the roster as the spawning guide.
8. Do the Carrier and the Heavy Gunship take the boss template (S11)? Does `boss.md` gain the gate's checklist and verb (S12)?
   **Recommended:** yes to both.
9. `ROCKETS.md`'s title names only the Missile Corvette, but four other ships fire its rockets (S8). Is retitling it part of "links and
   borders"? **Recommended:** yes.
10. Element values that stand on system pages: the Hacker's warning and lock, the Swarm's warning, the Ram's plates, the Support Ship's
    repair. Do they move to the element pages, with a link left on the system page? **Recommended:** yes, as the borders say.
11. Which of the 13 discrepancy candidates (2-research §D) does this phase fix in its own pages, and which become rows? Rows 1, 3 and 4
    are about module and system pages outside the scope, so they become rows.
