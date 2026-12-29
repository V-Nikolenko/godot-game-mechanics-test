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

# Round 2

VERDICT: APPROVED

I read the revised `3-plan.md` (all of it), `tasks.json` (all 27 tasks: t1–t26 and t9b), the diff of `2-research.md` and
`DECISIONS.md` since `3d46c7df`, and checked the plan's claims against the code, the system pages, `test_docs_integrity.gd`,
`test_enemy_docs.gd`, and the phase 2 and phase 3 tools. Read-only runs today: phase 2 `check_migration.py coverage` → `coverage: ok`;
phase 3 `check_move.py all` → `moves: ok (1718 rows, 23 records)`; `pointers.py` → `53 pointers, 0 lead to no heading`.
`git diff --stat 3d46c7df HEAD` touches only the plan folder and `DECISIONS.md`, so `SOURCE = 3d46c7df` holds.

## Round 1 findings

| # | Finding | Resolved? | Evidence |
|---|---|---|---|
| 1 | Parallel conversions collide; record check judges against `HEAD` | **Yes** | `tasks.json`: a strict chain t1→t2→t3→t4→t5→t6→…→t9→t9b→t10→…→t26 (t6, t14, t20 also list t4). *For every task* → *One task at a time* (plan line 27), §1.3 line 100, §2.3 line 158, §11 line 565. The `UNCONVERTED` allow-list is gone: the shape check switches on per page with its status line (§3.1 item 1, line 205). Cross-page edits have one owner each: the let-go paragraph (t6), the `attack_warnings.md` rows (t10 for the Swarm, t15 for the Hacker), the fence cells (t17), and each boss its own `destructible_parts.md` line (§2.4). |
| 2 | t14 links `BOMBS.md` without depending on t4 | **Yes** | t14 `dependsOn: ["t13","t4"]`; §6.12 line 399 states it. |
| 3 | Boss sections refer to sections their tasks do not get; the leash row depends on order | **Yes** | New §2.4 holds the shared boss mapping, the `#parts` / `#parts-1` rule and the let-go ownership. t5–t8 list `2.4`, and §6.2–§6.5 no longer say "as §6.2" or "see §6.3". t6 alone corrects `encounters.md` (§6.3 line 317; t6 acceptance criteria). t5, t7 and t8 are told not to touch it. I checked the brains: `carrier_brain.gd:380`, `fortress_brain.gd:535` and `twin_laser_drone_brain.gd:149` build `AnchorIdle` with `lose_radius`. `dreadnought_config.tres:72-74` sets `lose_radius` 1800, `lose_seconds` 4.0 and `hunt_leash_radius` 1400. |
| 4 | The bombs page would say the Bomber fires the torpedo and every bomb blinks | **Yes** | §6.1 lines 293–294 and t4's description and acceptance criteria are now right. `bomber.gd:42-44` has the gravity, mine and pursuit pools. `variant = 10` (`TORPEDO_TUBE`) appears only in `dreadnought.tscn`. `ENERGY_TORPEDO` is used only by `torpedo_tube_mount.gd`. `warning_time` is 1.0 in `gravity_bomb.tscn:22`, 0.0 in `pursuit_bomb.tscn:22` and 0.5 in `energy_torpedo.tscn:23`. `Bomber.drop()` overrides the gravity bomb's `warning_time` only, not the pursuit bomb's (`bomber.gd:104-125`). The `2-research.md` §D sentence is corrected. |
| 5 | Three tasks are over the 45 KB limit | **Yes** (accepted remedy) | t9 is split into t9 (Fighter, 32.8 KB) and t9b (Gatling + `ROUNDS.md`). The Carrier (56 KB) and the Dreadnought (53 KB) stay one page per task under the rule "a run that cannot finish continues" (*For every task* line 28, §2.4, both task descriptions). Every other group measures 45 KB or less. |
| 6 | The shape check is too weak | **Yes** | §3.1 now also requires `**Concepts:**`, the Design → Stats → Implementation order (per piece in `RACE_HAZARDS.md`), and the body patterns `IDEAS §`, `epic §`, `plan §` and `Phase \d+ t\d+`. §3.3 gives a failing synthetic case for each and passing safe cases (`Phase ladder`, `phase 2 of the fight`, `## Design checklist` between Design and Stats). `ROUNDS.md`, `ROCKETS.md` and `big_asteroid/HAZARD.md` pass every one of these today (I checked headings, Concepts and patterns). |
| 7 | The weapons decision was narrowed without the owner | **Yes** | It is now listed as an owner choice with its default (Summary line 19). It is applied to every weapon in *For every task* line 42, §1.3 and §10. It is recorded in `DECISIONS.md` (Phase 4, *Truth and discrepancies*), and it matches `docs/discrepancies.md:7`. |
| 8 | Missing per-task hints | **Yes** | *Undecided* lines are named: t7 for the Fortress 240 s (§6.4), t19 for the Power Source (§6.17), t21 for the graze, including the stale cell, and the dash panel (§6.19), and t20/t23 for allies (§6.18, §6.21). `enemy-roster.md:585` is in §6.15 and in t17's acceptance criteria (verified: "0.9 s warning line first"). t23 is told to `grep -rl AllyFighter tests`, and the list in §6.21 matches today's grep exactly. §4 names `test_enemy_docs.gd:4`, and a grep confirms the hit list (25 `ENEMY.md`, the roster, `templates/enemy.md`, `test_enemy_docs.gd`). |

**All 8 round-1 findings are resolved.**

## Fresh review: what holds

- **planSections, task by task.** Each conversion task gets *For every task*, §2.1–§2.3, its own §6.x and §10; the four bosses also
  get §2.4. I found no remaining reference to a section a task does not get.
  - The §6.x texts now point only at §2.4 (given to t5–t8), at the audits, and at the earlier tasks' results.
  - t1 gets §3 (with 3.1–3.3) and §2.3, which hold the area table and the page keys.
  - t3 gets §5, §2.2 and §2.4 (the boss template's content).
  - t24 gets §7. t25 gets §8 and §3.1 (`_combat_row_messages()`). t26 gets §9, §1.2, §11 and §12.
- **Ordering.** The strict chain removes the collisions. The real content dependencies are respected inside it:
  - t6, t14 and t20 come after t4 (`BOMBS.md`);
  - t22 comes after t21 (the track mine);
  - t10 comes after t5 (the Carrier's pointer to the Swarm);
  - t17 comes after t16 (the twin beam rows in `BEAMS.md`);
  - t24 and t25 come after every conversion.
- **The gate design works with the existing code.**
  - `_row_messages()` already compares only the label before ` — ` (`test_docs_integrity.gd:390`). So `Implemented — placed nowhere` on a
    heading link to a page with `Implemented` passes, as §3.3 expects.
  - `_slugs()` numbers duplicate anchors `-1`, so `#parts` / `#parts-1` is right.
  - `_template_messages()` takes the gate script, so a boss-template test reuses it.
  - Everything is cheap: file reads and regular expressions only.
- **Facts spot-checked in the code.** These are true:
  - Ordernance and torpedo tube:
    - `Kind` enum (`PURSUIT_BOMB` = 2) and `hazard_pull_scale()` (`enemy_ordnance.gd:212`);
    - `max_travel_margin` 120;
    - gravity bomb lifetime 16 s / 1800 px;
    - `Bomber._bomb_pool_size()`;
    - tube `launch_speed` 160 and `charge_seconds` 1.0.
  - Hijack pulse:
    - `speed` 900 and `claim_radius` 16;
    - lifetime 1.6 s / 1400 px (`hijack_pulse.tscn:11-12`);
    - the config's `hijack_range` 650, `max_claims_per_pulse` 3, `pulse_telegraph` 0.9 and period 6–8.
  - Values on system pages:
    - the hijacked-rocket tuning on `jamming_and_emp.md:194`;
    - the Swarm's 0.12 s (`BURST_COMMIT_LIGHT`) and the Hacker's 1.6 s on `attack_warnings.md`.
  - Track mine: 30 / 0.4 / 46 / 8 in group `mines`.
  - Heavy Gunship: `ContactHitBox` damage 30, against "20" at `assault.md:459`; the cue conflict at `assault_levels.md:457` / `487`;
    `lose_radius` 1500.
  - Other ships:
    - Carrier `lose_radius` 1800 and `idle_radius` 220;
    - idle profiles LOOP / LOOP / ESCORT;
    - the Swarm's `boost_lead` read from the config (`swarm_drone.gd:67`).
  - Rockets: `turn_rate` and `lead_max` exist with difficulty levers.
  - Lasers:
    - the fence's `telegraph_seconds` 0.8 is not overridden anywhere in the fence or emitter;
    - `laser_wall.tscn` sets `hit_mask_override = 128`, and `ally_fighter.tscn`'s HurtBox is on layer 128, so allies die in it.
  - Routes: no `*RouteActions` class exists outside the real `RouteActions`; the invented names are in exactly 8 enemy pages, the
    roster and the discrepancy row.
- **Scope.** Every item of the phase scope maps to a task or to §12 with a reason. The research weighs its approaches against each other
  (A–E tables). Nothing duplicates an existing tool: `check_move.py` is a copy of phase 3's, and `rehome.py` is new because nothing did that before.

## New findings

All are minor. An implementing agent can handle each with the fix below, and none would make an unattended run write false
documentation or stall the chain.

### 1. Minor — the Fighter page already has a `**Status:**` text, so the t1 sweep may catch it

**Task:** t1

**Evidence**
- `assault/scenes/enemies/fighter/ENEMY.md:7` reads `> **Status:** the brain flies attack runs — …` (a blockquote).
- §3.1 item 1 (plan line 205) switches the check on for "each file that has a `**Status:**` line anywhere". It then says "Today exactly
  `big_asteroid/HAZARD.md`, `ROUNDS.md`, `ROCKETS.md` have one".
- t1's acceptance criteria say every other page is skipped.
- A filter of the form `text.contains("**Status:**")` sweeps the Fighter page and fails t1's gate. The plan's fallback, "fix that page's
  shape in t1", would then pull t9's conversion into t1.

**Fix:** in §3.1, define the switch as "a line that begins with `**Status:**`", the same test `_row_messages()` uses at line 389. Say that
the Fighter's `> **Status:**` blockquote does not count, and that t9 removes it.

### 2. Minor — §6.10 tells t12 to move the Support Ship's shield timings out of a comparison table that §2.2 says stays

**Task:** t12

**Evidence**
- §6.10 (line 380) and §2.2 (line 146) say to move "Support Ship repair, shield and regen (3.0 / 1.5 / 4.0, stated only there)" from
  `health_and_armour.md`.
- In `health_and_armour.md`, 3.0 / 1.5 / 4.0 is:
  - the *Support Ship ward* row of the enemy-shield comparison table (line 212);
  - and also the stated default "a shield that sets nothing of its own" (line 208; `enemy_shield.gd:60,64`).
- Only the Stats rows *Support Ship repair* (line 204) and *Plates of a Ram Corvette* (line 205) are one element's values.
- `support_ship_config.tres:32-34` sets the three timings explicitly.

**Fix:** in §6.10, move only the *Support Ship repair* and *Ram plates* rows, leaving a link. The ward row stays in the comparison table.
The Support Ship page states its own shield values (`shield_capacity`, `shield_regen_delay`, `shield_regen_seconds`,
`shield_reboot_seconds`) in Stats and links the table.

### 3. Minor — `rehome.py` re-homes only the phase 2 and phase 3 records, but this phase's own records are checked as a whole

**Tasks:** t1 (and every later conversion)

**Evidence**
- Phase 3 `check_move.py`'s `records()` checks `home_problem()` for every row of every record in the folder, not just the running
  task's.
- In this phase, a later task that renames or removes a heading named as a home in an earlier task's `migration/tN.md` therefore fails
  its own `check_move.py <key>`. Examples: rows homed into the roster's per-enemy sections that t24 cuts, or a Carrier row homed into a
  Swarm heading.
- §3.2 has `rehome.py` rewrite only the phase 2 and phase 3 folders.

**Fix:** in §3.2, have `rehome.py` also rewrite the *Home* cells in `docs/plans/cmy8mfnbl01czo32xx4s3sexz/migration/`, and say in §2.3 that
an earlier task's record of this phase may be re-homed this way. The failure message names the record, so the agent can also fix it
by hand; this only makes the fix mechanical.

### 4. Minor — the count of phase 3 sentences that survive only word for word is low

**Tasks:** t9b, t11, t14, t17, t18, t19, t20 (and t21, t24)

**Evidence**
- I used phase 3's own `sentences()` / `owner()` and counted the phase 3 old sentences whose only living copy is under
  `assault/scenes/` or in the roster. There are 117, not 82:
  - `RACE_HAZARDS.md` 53;
  - roster 33;
  - `MINES.md` 8, `ROCKETS.md` 6, `ROUNDS.md` 1;
  - 16 more spread over the Bomber, Fighter, Bonus Drone, Defense Turret, Shield Generator, Hacker, Laser Tender, Ram, Swarm, `BEAMS.md`,
    Turret Group and Wreck pages.
- The general rule in *For every task* (line 47) already covers them: run phase 3's `check_move.py all`, and add a row to the record it
  names.
- But §1.1 S2, §2.3 and §6.19 / §7 present 51 + 31 as the complete set, so an agent may be surprised.

**Fix:** in §2.3, say "about 117, mostly in `RACE_HAZARDS.md` and the roster; also `MINES.md`, `ROCKETS.md` and single sentences on about a
dozen element pages", and keep the general instruction.

### 5. Minor — a wording conflict about who edits `test_docs_integrity.gd`

**Task:** t3

**Evidence**
- §3.1 (line 196) says "only t25 changes it again" after t1.
- But §5 (line 278) and *For every task* line 24 have t3 add `test_the_boss_template_satisfies_the_enemy_gate` to the same file.
- t3 does not get §3.1, so it builds correctly. The sentence is only misleading for t25, which reads §3.1.

**Fix:** in §3.1, say "only t3 (the boss-template test) and t25 change it again".

## Calibration

- None of the five findings can make the chain stall without a clear message, or make a page state something false:
  - 1 and 3 fail loudly in the gate or the record check, with a message that names the cause;
  - 2 conflicts with the plan's own border rule in §2.2, which t12 also receives;
  - 4 is covered by the general rule;
  - 5 is wording.
- The two largest pages (t5, t6) are still a run-length risk. The plan names it and gives the continue rule, as phase 3 did.
- The plan is ready for unattended implementation.
