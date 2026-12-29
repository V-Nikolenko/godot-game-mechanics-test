VERDICT: CHANGES_REQUESTED

# Plan review — phase 4: combat content documents

I read `1-context.md`, `2-research.md`, `3-plan.md`, `tasks.json`, the audits, the phase 3 plan, report and decisions, the writing
rules, the templates, `docs/discrepancies.md`, `docs/game-reference.md`, both gate tests and the phase 2/3 tools. I also checked the
plan's claims against the files.

## What holds

- **Inventory.** `find assault -name "*.md"` gives 49 files under `assault/scenes/`: 25 `ENEMY.md`, 11 `HAZARD.md`, 2 `STRUCTURE.md`,
  6 `RACER.md`, `RACE_HAZARDS.md` and 4 family pages. In tasks.json each of them belongs to exactly one task (t4–t22). No file is left
  out and none is owned twice. The two new pages belong to t4 (`BOMBS.md`) and t23 (`ALLY.md`).
- **Code facts.** These match the code:
  - `space_fortress_config.gd:75` `beam_spin_rate`; `.tres:7` `max_health = 1500`.
  - `fighter_config.tres:55` and `gatling_interceptor_config.tres:43` set `idle_profile = 1` (LOOP); `support_ship_config.tres:56`
    sets `5` (ESCORT). The enum is in `idle_profile.gd:23`.
  - `twin_beam.tscn:8` `telegraph_seconds = 0.8`, and the fence instances `twin_beam.tscn`.
  - Fang (`fire_cd` 1.4; `initial_delay` 20; `lunge_cooldown` 10; `lunge_cruise` 1.0).
  - Isac (`fire_interval` 0.25, `aim_tol` 120). The header of `isac_prowl_state.gd:1` says "densest part of the field".
  - Booster Gold (`fire_cd` 1.0; `cooldown` 12; `initial_delay` 25). All six racers set `permanent_charges = 10`.
  - `race_participant.gd:23` "Player ignores this".
  - The track mine `mine.gd:8-17` (30 / 0.4 / 46 / 8, group `mines`). No scene instances `obstacle.tscn`.
  - The Ally: `.tres` `bullet_damage` 20, script fallback 10, pool 8, contact damage 25; nothing reads `aim_mode`.
  - `energy_torpedo.tscn` `kind = 2`, and `hazard_pull_scale()` returns 1.0 for every non-mine kind (`enemy_ordnance.gd:212`).
  - `Bomber._bomb_pool_size()` (`bomber.gd:48`).
  - `dreadnought_brain.gd:767` (`lose_seconds` or `hunt_leash_radius`).
- **Links.** The four `#parts-modules-…` links in `destructible_parts.md:148-151` are as the plan describes. So are the six
  `RACE_HAZARDS.md` links, `BEAMS.md#pulse-ring-energyring-t3` and `#the-owner-contract`.
- **Earlier checks are green today.** Phase 2 `check_migration.py coverage` → `coverage: ok`. Phase 3 `check_move.py all` →
  `moves: ok (1718 rows, 23 records)`. `pointers.py` → 0 dead.
- **t2 renames the gate headings safely.**
  - Only `test_enemy_docs.gd:16,24,350`, the 25 `ENEMY.md`, `templates/enemy.md:40` and `enemy-roster.md:62,66` carry the tags.
  - `_template_messages()` in `test_docs_integrity.gd` reads `gate.HEADING`, so the template test follows the rename.
  - `_table_rows()` skips the first table row whatever it says, so the new column header is safe.
- **The boss template (t3) does not conflict with `test_enemy_docs.gd`.** That test reads only `ENEMY.md` files and the roster. A
  boss page needs `## Design checklist` as a level-2 heading, because `_section()` stops at the next `## `; the plan's shape keeps that.
- **The new checks are cheap.** They read files and run regular expressions; there is no scene instancing.
  - Turning on the status comparison for rows that link a heading breaks no row today. I compared every anchored row whose page has a
    `**Status:**` line: no mismatch.
  - The only rows that the "nine combat sections link a page" check fails today are the four in `UNDOCUMENTED_ROWS`.
- **Scope.** Every scope item maps to a task or to §12, apart from the weapon-decision reading in finding 7. The research gives
  tradeoffs, and its sources support its claims.

## Findings

### 1. Blocking — the parallel conversions (t4, t5, t7–t19, t21, t23) collide on shared files, and the record check cannot tell their changes apart

**Tasks:** t4–t23

**Evidence**
- In `tasks.json`, these tasks depend only on t1–t3, so the board may run them at the same time.
- Plan §11 (line 499) handles the shared files only with "edit only your own lines".
- Phase 3 relied on running one task at a time: its `3-plan.md:556` says "the board has run the tasks of an epic one after another on
  one branch".

**What breaks if the tasks run concurrently**
- **The allow-list.** `UNCONVERTED` (§3.1 line 172, §2.1 step 8) is one array in `test_docs_integrity.gd` that every conversion edits.
  Neighbouring lines conflict in a merge. In one shared working tree it is worse: `test_the_unconverted_list_only_shrinks` fails task
  A's gate when task B's page already passes but B has not yet deleted its line.
- **This phase's `check_move.py`.** It decides what "this change removed" from the difference with `HEAD` (phase 3 `check_move.py`,
  the `else:` branch near the end: "tasks do not commit, so what the last commit still had was removed by this change"). In a shared
  tree, one task's check demands rows for another task's deletions.
- **Neighbouring lines in shared files:**
  - `destructible_parts.md:148-151`: four neighbouring lines, one for each of t5, t6, t7 and t8.
  - `docs/discrepancies.md`: t22 removes seven neighbouring rows; t7 and t24 remove rows; t6 and t8 add rows.
  - Neighbouring index rows in `game-reference.md`.
  - The `attack_warnings.md` Stats table: t10 and t15.
  - The phase 2/3 record files, whose *Home* cells `rehome.py` rewrites for many tasks.
  - The Carrier page, which t10 edits (§6.7).

**Fix** — do one of these:
- (a) Say in *For every task* and in §11 that t4–t23 run one at a time, and make that true with a `dependsOn` chain.
- (b) Make the shared state concurrency-safe:
  - Drop the central `UNCONVERTED` array. The shape check applies in full to every page that has a `**Status:**` line. Pages without
    one are only counted, and t25 asserts that the count is 0. No conversion then edits the test file.
  - Give the cross-page edits to a single owner: the `destructible_parts.md` links, the discrepancy rows and the index rows go to t25,
    or to the page's own task with the others depending on it.
  - Make `check_move.py <key>` judge only that task's own areas, not the difference with `HEAD`.

### 2. Blocking — t14 links a page that t4 writes, but does not depend on t4

**Task:** t14

**Evidence**
- §6.11 (line 351) tells t14 to "Link `BOMBS.md` (mines share the `EnemyOrdnance` base) instead of restating the base".
- In `tasks.json`, t14 depends only on `["t1","t2","t3"]`.
- If t14 runs before t4, either:
  - the link is dead and `test_every_link_in_a_living_document_works` fails, or
  - the base facts are cut from `MINES.md` with no home.
- t20 gets this dependency for `gravity_field`; t14 does not.

**Fix:** add `t4` to t14's `dependsOn`.

### 3. Blocking — the boss tasks point at plan sections they are not given

**Tasks:** t5, t6, t7, t8

**Evidence** — a conversion task gets only *For every task*, §2, its own §6.x and §10.
- **t8**, §6.5 line 297: "Parts, phases …, encounter tails: as §6.2". t8 does not get §6.2.
- **t7**, §6.4 lines 290–291: "as §6.2" and "see §6.3". t7 gets neither.
- **t6**, §6.3 line 280: "see §6.2". The `#parts` / `#parts-1` warning about which link to repoint is only in §6.2.
- **t5**, §6.2 line 271: "create the *document is wrong* row that t6 describes (§6.3)". t5 does not get §6.3.

**The leash row also depends on order**
- §10 line 479 says "t6 adds a row; t5, t7 extend it", but t5 and t7 do not depend on t6.
- t4, meanwhile, corrects the system page `hazards.md` directly (candidate 5). This is inconsistent with t6 only adding a row about
  `encounters.md`.

**Fix**
- Add `"6.2"` to the planSections of t6, t7 and t8, or rewrite §6.3–§6.5 to stand alone.
- Make t6 the only owner of the leash point:
  - It checks all three brains: `carrier_brain.gd:380` and `fortress_brain.gd:535` use `AnchorIdle` with `lose_radius`;
    `dreadnought_brain.gd:767` uses `lose_seconds` and `hunt_leash_radius`.
  - It writes one row, or corrects the paragraph in `encounters.md` itself, as t4 does for `hazards.md`.
- Drop the "extend the row" steps from §6.2, §6.4 and §10.

### 4. Blocking — §6.1 tells t4 to write two false statements on the new bombs page

**Task:** t4

**Evidence**
- §6.1 (line 259) says "*Who fires them*: Bomber (all three), Dreadnought (torpedo only…)", where "all three" means gravity bomb,
  pursuit bomb and energy torpedo.
- The Bomber never fires the torpedo:
  - Its pools are `GravityBombPool`, `MinePool` and `PursuitBombPool` (`bomber.tscn:123-138`, `bomber.gd:42-44`).
  - `EnemyOrdnanceScenes.ENERGY_TORPEDO` is used only in `torpedo_tube_mount.gd:35-40`.
  - The audit's "all three bomb pools" (`audit/enemies_a.md:846`) means gravity, mine and pursuit; the plan misread it, and
    `2-research.md` §D repeats it.
- The same bullet lists "warning blink" among what all three share. `pursuit_bomb.tscn:20-22` sets `arm_delay = 0.0` and
  `warning_time = 0.0`; the audit's own outline says the pursuit bomb "gives no warning".

**Fix:** correct §6.1:
- The Bomber drops the gravity bomb and the pursuit bomb, and mines (which `MINES.md` covers).
- The Dreadnought's torpedo tube fires the energy torpedo.
- The warning blink belongs to the gravity bomb and the torpedo only.
- Correct the same sentence in `2-research.md` §D.

### 5. Minor — three task groups are larger than the plan's own limit, and nothing is planned for a run that cannot finish

**Tasks:** t5, t6, t9

**Evidence**
- §1.3 (line 96) says "Each task is at most about 45 KB of old text".
- Measured with `wc -c`: t5 is 56.1 KB, t6 is 53.3 KB, and t9 is 57.6 KB (Fighter 32.8 + Gatling 18.4 + `ROUNDS.md` 6.3). t16 is 45.1 KB
  and t10 is 44.3 KB.
- These are full rewrites, with every Stats value checked against the code, a record row for every gone sentence, and re-homing in the
  earlier records. Phase 3's largest area was 34 KB of mostly moved text, and every one of its tasks was medium.

**Fix**
- Split t9 into the Fighter, and the Gatling Interceptor plus `ROUNDS.md`.
- For t5 and t6, do one of these:
  - Split each into two sequential tasks: Design, checklist and Stats with the truth check; then Implementation, records, re-homing and
    links. The page leaves `UNCONVERTED` in the second task.
  - Or add phase 3's rule to *For every task*: a run that cannot finish keeps its record and notes, and the next run continues.

### 6. Minor — the shape check cannot see an unconverted body under a new status line

**Task:** t1

**Evidence**
- §3.1 item 1 (lines 168–172) checks three things: a status line, plan paths, and history in headings.
- A page that gains a status line on top of its old text passes and is then forced out of `UNCONVERTED`.
- *For every task* › *History* (line 40) forbids history in the text as well, but nothing checks it. The research proposed `plan §`
  (`1-context.md`, *Tests to add*).

**Fix:** add cheap checks to `_element_doc_messages()`:
- a `**Concepts:**` line;
- `## Design`, `## Stats` and `## Implementation`, in that order. `RACE_HAZARDS.md` checks its per-piece `###` headings instead.
  `ROUNDS.md`, `ROCKETS.md` and `big_asteroid/HAZARD.md` already pass this; I checked their headings.
- history patterns in the body that are safe from false hits: `IDEAS §`, `epic §`, `plan §`, `Phase \d+ t\d+`.

Each needs a synthetic failing case in `test_an_element_document_off_the_shape_fails`.

### 7. Minor — the plan narrows the owner's weapons decision without asking

**Tasks:** t4, t11, t14, t17 (all tasks via *For every task*)

**Evidence**
- *For every task* (line 39) and `DECISIONS.md:322` apply the owner's decision of 2026-12-28 to the player's weapons only; enemy
  weapons use the normal *Undecided* rule.
- The phase scope says "weapons are described as they work now, and odd points go under 'Waiting for the weapon rework'", without that
  limit. `docs/discrepancies.md` (rules at the top) says "A row about a weapon goes under Waiting for the weapon rework".
- The *Choices with the default I took* list (lines 12–17) does not mention this reading.

**Fix:** either list it among the owner's choices, with the reason, or follow the scope as written for enemy weapons too.

### 8. Minor — some per-task hints are missing or point at the wrong place

**Tasks:** t2, t7, t17, t19, t21, t23

**Evidence**
- **Open *Undecided* rows on converted pages** are not named in §6. The general rule in §10 covers them, but these are easy to miss:
  - t21: the `race_asteroid` graze row (its text quotes `RACE_HAZARDS.md` as saying "the contact box is disabled"; correcting the page
    makes that cell stale) and the `dash_panel` above-the-screen row.
  - t7: the Fortress 240 s row, which names its `ENEMY.md`.
  - t19: the Power Source EMP stun row.
- **The fence warning.** `enemy-roster.md:585` also says the fence warns "0.9 s … first". §6.14 names only line 52, and t17's
  acceptance says "everywhere".
- **t23's tests.** It names only `test_rail_baselines.gd`. `AllyFighter` is also used in `test_enemy_beams.gd`, `test_energy_ring.gd`,
  `test_contact_hitbox_geometry.gd` and `test_enemy_contact_damage.gd`, among others.
- **t2's pointers.** §4 sends t2 to `tests/README.md` (about lines 1231 and 1288) and to the documentation skill for `IDEAS §43`. Neither
  contains it. The hit that is actually missing from the list is the header comment `test_enemy_docs.gd:4`.

**Fix**
- Add one line per affected §6 subsection naming the open *Undecided* rows the page must carry, and the row cells to reword.
- Add `enemy-roster.md:585` to §6.14, or hand it to t24.
- Tell t23 to find its tests with `grep -rl AllyFighter tests`.
- Point §4 at `test_enemy_docs.gd:4`.
