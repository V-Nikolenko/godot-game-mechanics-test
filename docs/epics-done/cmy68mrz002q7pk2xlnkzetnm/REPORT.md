# Documentation foundation: audit, target structure, writing standards, game reference index and docs skill — completion report

Epic `cmy68mrz002q7pk2xlnkzetnm`, phase 1 of the idea `cmy68ho4g00wxqs2ygi46oxq3`. Built 2026-12-27 → 2026-12-28 on `agent/auto-dev`. The
game did not change: no `.tscn`, `.tres` or game `.gd` file was edited. The only code is one test.

The project now has writing rules with seven templates, one index of all game content, a list of where documents and the game disagree,
one documentation skill and an automatic check for broken links and missing index rows. **Most element documents are still not written or
moved; that is the next phase.**

## What was built

| Task | What shipped | Main files | Commit |
|---|---|---|---|
| t1 | The writing rules, seven templates, a map of `docs/` | `docs/standards/documentation.md`, `docs/standards/templates/`, `docs/README.md` | `4ce42dcd` |
| t2 | The check for links and headings, and the two broken links fixed | `tests/integration/test_docs_integrity.gd`, `global.md` | `a5c1ec3f` |
| t3 | The list of discrepancies | `docs/discrepancies.md` | `ea33cdd8` |
| t4 | The game reference: what the player meets; the index check | `docs/game-reference.md`, the test | `26a357c0` |
| t5 | The game reference: the player's things, missions, systems | `docs/game-reference.md`, the test | `aafc84fa` |
| t6 | One skill in place of the old one | `.claude/skills/game-documentation/SKILL.md`; `updating-project-docs` deleted | `bb7b9c7b` |
| t7 | The big asteroid document on the hazard template | `assault/scenes/hazards/big_asteroid/HAZARD.md` | `f1d726d8` |
| t8 | The scoring page moved, rewritten and checked against the point values | `docs/game/systems/scoring.md` (was `docs/scoring_guide.md`) | `e3f038ef` |
| t9 | Pointers from `CLAUDE.md`, `PROJECT.md` and `game-structure.md`; the two record indexes and `tests/README.md` brought up to date; this dossier | docs only | this run |

Preparation: research `3f440762`, plan `c2ff9646` and `f6ac7e8c`, reviews `eff93162` and `1872e377`.

## How it was verified

`tests/integration/test_docs_integrity.gd`, 17 tests, about 0.9 s alone. Every check has a made-up case that proves it can fail.

| It checks | Tests |
|---|---|
| Links and headings in every living document | `test_every_link_in_a_living_document_works`, `test_a_dead_link_fails`, `test_links_that_must_not_fail`, `test_heading_anchors`, `test_records_are_not_checked` |
| The enemy template against the enemy gate | `test_the_enemy_template_satisfies_the_enemy_gate` |
| One index row per id the code has; statuses; document cells | `test_the_game_reference_lists_everything_the_code_has` and its failing cases |
| The points table against every `*_config.tres` | `test_the_scoring_table_matches_the_configs` |

The full gate, `bash /agent/verify.sh`, passed on the last run: 4763 of 4763 tests, GUT time 221 s (limit 240 s), output 506 KB.

**The gate cannot see** whether a sentence or a status is true, whether the rules are clear, or whether the skill is picked up and followed.
The check also does not sweep the index sections that have no list in the code (player characters, enemy weapons, permanent upgrades, lore
logs, destinations and missions, gameplay systems), and it does not read files in dot folders, so the skill's own links are unchecked.

## Decisions and course changes

- **The plan was sent back once.** Review round 1 was `CHANGES_REQUESTED`: the first task was not given the section defining the index; the
  rules page had to name pages that did not exist yet and would then fail its own link check; the size limit of the index was too small;
  missions, player characters, interactables and lore logs had no home. All nine findings were answered and round 2 approved.
- **Element documents stay beside their scenes**, and the rest go to `docs/game/<category>/`. Moving everything under `docs/` would have
  broken the enemy gate and many links.
- **The skill replaces the old one** rather than extending it, so there are never two. One line of the weapon-loadout plan was updated.
- **Scoring:** the plan took the skill challenges' start times from `SkillChallengeResource`; the game reads them from the level layout's
  events, and the page follows the code. Two figures of the old page that nothing in the game supports were dropped; the advice stays in
  words.
- **The big asteroid** did not fit the structure and hazard template, which gained a *How it works* heading.
- **Discrepancies grew while building**: writing rows from the code found more places than the audit had, several of them in scoring.

## Numbers

### Game reference rows, on 2026-12-28

| Section | Rows | `not documented yet` | Link into `docs/architecture/` or `SHIP_MODULES.md` |
|---|---|---|---|
| Enemy ships | 18 | 0 | 0 |
| Stationary enemies | 8 | 0 | 0 |
| Bosses | 2 | 0 | 0 |
| Hazards | 11 | 0 | 0 |
| Structures | 2 | 0 | 0 |
| Enemy weapons | 7 | 0 | 4 |
| Allies | 1 | 1 | 0 |
| Racers | 6 | 0 | 0 |
| Race track pieces | 7 | 2 | 0 |
| Player characters | 3 | 0 | 3 |
| Main weapons | 5 | 5 | 0 |
| Sub-weapons | 2 | 0 | 2 |
| Ship modules | 15 | 0 | 15 |
| Permanent upgrades | 2 | 0 | 2 |
| Pickups | 12 | 0 | 12 |
| Interactables | 1 | 0 | 1 |
| Lore logs | 3 | 0 | 3 |
| Destinations and missions | 11 | 0 | 11 |
| Gameplay systems | 27 | 0 | 23 |
| **Total** | **143** | **8** | **76** |

- **Without a document (8):** Ally Fighter; the race's finish line and track obstacle; the five main weapons.
- **Still inside a larger page (76):** 59 into `docs/architecture/modules/`, 16 into `SHIP_MODULES.md`, 1 into `PROJECT.md`.
- The next phase's work list is these 84 rows.
- **Statuses:** 134 `Implemented`, 7 `Experimental`, 1 `Designed, not implemented`, 1 `Proposed`.

### Open discrepancies, on 2026-12-28

**43** rows in [`docs/discrepancies.md`](../../discrepancies.md): **28** where a document is wrong and **15** undecided, where the game may be
the wrong side and the owner decides.

### Other figures

The writing rules are 164 lines (limit 200). The index is 32 KB (limit 40 KB).

## Known gaps

- **Nothing checks truth.** Index sentences and statuses were written from the code, and a later change to the game can make one false
  without any failure.
- **The documents are mostly as they were.** The audit found all six racer documents wrong in their numbers; they are recorded, not fixed.
- **One error is in this phase's own rules page:** it sends a lore log to the page of an interactable that shows it, and no interactable
  does. It is recorded in the discrepancy list; the next phase must choose the home of lore logs.
- **No templates** for racers, missions, interactables, allies or player characters, though their homes are decided.
- **Scoring may have bugs** that the page marks as undecided: a first hit usually costs no combo, a wave bonus can pay before the later
  ships arrive, and a ship left from the last section counts towards a new wave.
- **`CLAUDE.md` is still very large.** It only gained pointers.
- **The check can fail unrelated work**, on purpose: a new weapon, enemy or pickup without an index row, or a renamed heading that a
  document links to.
- **Records are not checked** and hold dead links.

## Links

- Plan directory: [`docs/plans/cmy68mrz002q7pk2xlnkzetnm/`](../../plans/cmy68mrz002q7pk2xlnkzetnm/)
- Decision log: [`docs/ideas/cmy68ho4g00wxqs2ygi46oxq3/DECISIONS.md`](../../ideas/cmy68ho4g00wxqs2ygi46oxq3/DECISIONS.md) → *Phase 1 - as built*
- Entry points: [game reference](../../game-reference.md), [writing rules](../../standards/documentation.md), [map of docs](../../README.md)
