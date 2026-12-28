VERDICT: CHANGES_REQUESTED

# Plan review, round 1

The structure is good: 16 pages, split first, one owner for every line, and nearly every correction holds in the code. What must change is the
safety net (it prints `ok` while value tables are lost), two acceptance criteria that cannot be met, and two "facts" that are false in the engine.
All of it is repair of the plan and its scripts; the task list can stay.

Method: scripts were run in a clone under `/tmp`; two claims were run in Godot 4.6.3 in a copy of the project. Nothing in the repository was changed
except this file.

## Blocking

### 1. `check_move.py` does not see lost table values
`check_move.py:77` cuts tables into cells and `:81` ignores every piece under 25 characters. Values stand in short cells.

- Deleted all 13 enemy rows and the header of the roster's hazard table (`enemy-roster.md` 721-735): `moves: ok (22 records)`, and `list t9` is empty.
- Replaced speed, damage and lifetime of all six rounds, and impact and life of all five rockets (roster 817-822, 860-864): `moves: ok`, `list t4` empty.
- 273 pieces with a digit in the areas are under the limit: t9 63, t4 44, t16 39, t20 21, t5 18, t8 17.

These tables are what t4, t9, t16, t19 and t20 move. Section 8 says "every vanished sentence needs a row".

**Fix.** Treat a table row as one statement, and drop the floor for a piece with a digit. Tried in the clone:
in `blocks`, replace `(?<=\|)\s*(?=[^|\n])` by `(?<=\|)[ ]*\n`; in the length test use
`len(words(piece)) >= 25 or re.search(r"\d", piece) and len(words(piece)) >= 6`. The untouched tree still prints `ok`; both losses above are then
reported row by row. Add this case to the "was tried" paragraph of section 2.
**Tasks:** all of t2-t23, mostly t4, t9, t16, t19, t20.

### 2. A row covers sentences nobody is shown, and a home can be one letter
`check_move.py:128-138` lets a row stand for the gone sentences after it, up to 1,000 characters, across paragraphs and bullets. `home_problem()` (`:96`)
accepts any substring of any heading.

Test: emptied the three `PROJECT.md` bullets of t6 (16 gone sentences) and wrote three rows, all with the home `global.md → e`. Result: `moves: ok`.
So "the row limit makes lazy rows impossible" (section 8) is false. An honest run is at risk too: after a row for a bullet's first sentence, the script
never names the others, such as "`BaseEnemy` does not adopt `DamageReaction`" (line 166).

Also, `moves: ok (22 records)` is the length of `AREAS`: `all` prints it today with no record at all (`:152`), and a task without its record gets
`moves: ok (0 records)`.

**Fix.** (a) A row covers only gone sentences of the same paragraph, list item or table. (b) The place must be the beginning of a heading or bold opening, at
least 5 characters. (c) `all` fails for a key without a record file and counts files. (d) Print the sentences covered by a row that does not quote them, so the
writer reads them. Correct the sentence in section 8.
**Tasks:** t2-t24.

### 3. The acceptance criteria of t2 and t3 cannot be met
t2: "`check_move.py all` reports nothing outside this task's own area"; t3 the same for t2 and t3; section 4.3: "a sentence outside your own areas that is
reported was damaged: restore it". But section 4 also orders them to repair pointers, and those stand in other tasks' areas. The visible text
`[global.md](…)` counts as words (`:51`).

Measured: 24 sentences in the areas name `assault.md` and 41 name `global.md`; none is in the area of the task that splits that page. Repairing 39
`global.md → *moved heading*` pointers made the script report 27 sentences, in the areas of t4, t6, t7, t9, t10, t12-t15, t17, t18 and t20. The agent must
then either leave the pointers wrong or break the criterion.

**Fix.** Ignore page names in `words()`: `text = re.sub(r"[\w./-]+\.md\b", " ", text)`. Tried: with it, repaired pointers in `PROJECT.md` and the module files
report nothing (13 before). Where a heading's name inside a pointer changes too (*Boss reinforcements*, *Mines and the Mine Layer*), allow a row; see finding 4.
**Tasks:** t2, t3.

### 4. A task that changes another task's sentence has nowhere to write the row
`check(task)` reads only `migration/<that task>.md` (`:111`), while "For every task" says the rows go into `migration/<your key>.md`. A row for somebody else's
line is ignored in silence, and the default run then fails under the other key. This will happen often:

- t23 removes history marks from text owned by t2 and t3 (directory maps, *Links*); t4-t22 edit the same maps. Simulated: one line of
  `assault.md` 20-66 changed after t2 gives `t2: assault 22: no row`.
- **t15 and t17.** Section 5.12 tells t15 to leave the internals page in place, so every sentence of its lines 1-136 still counts as present and t15's check
  proves nothing. When t17 deletes the file, the run reports 45 lines under **t15**. t17 did not merge that text.
- **t10 and t19.** Line 1527 of `global.md` ("EMP on structures") is in t19's area, but 5.7 gives it to t10 and says "tell it in your report". t19 does not depend on
  t10, never gets that report, and 5.16 does not mention the paragraph.

**Fix.** Let the script collect the rows of all records and match each to the area that holds its page and line; say in "Nothing gets lost" that a row goes into the
record of the task that made the change. In 5.12: t15 **cuts lines 1-136 from the internals page** and leaves sections 3-8 (the index link `#4-skill-challenges` stays
valid); in the clone the cut makes t15's own run report the text. Move `global` 1527 from t19 to t10 in `AREAS`, and correct 5.7.
**Tasks:** t10, t15, t17, t19, t23, and every task that edits shared text.

### 5. `pointers.py` is blind to new pages and crashes on a deleted one
It uses plain `git ls-files` (`:16`), and tasks do not commit.

- A new `assault_levels.md` plus the pointer `assault_levels.md → *No such heading at all*`: not reported. After `git add` it is. So t2, t3 and every task that writes a page
  pass "lists no new dead pointer" without a check of the pointers into it.
- With the internals page removed by `rm`: `FileNotFoundError`. That is t17.

**Fix.** As in `check_move.py`: `git ls-files -co --exclude-standard` and skip paths that do not exist.
**Tasks:** t2-t23, above all t2, t3, t17.

### 6. False "undecided" row: EMP Blast and the Bonus Drone
Section 5.7 (from audit C5 and audit 2.6): EMP Blast "switches off enemies that do not answer EMP (Power Source, Bonus Drone), so they cannot be hit". Wrong for the Bonus Drone.
The game spawns it only through `level_1_director.gd` `_spawn_bonus_drone()`, with a route. `route_follower.gd:164` calls `set_route_driven(true)`, and
`base_enemy.gd:284` `answers_emp()` is `is_ai_driven() or is_route_driven()`. Run in the engine, with the director's own route:
`route_driven=true answers_emp=true`; after the blast `process_mode` is unchanged and `is_emp_disrupted()` is true. So it stops and can be shot, like any route ship.
Only the bare drone of the tests (`test_emp_blast_module.gd:96`) is frozen.

**Fix.** Name only the Power Source in 5.7, in audit C5 and in audit 2.6, because t10 reads all three. `tests/README.md` 748 ("the bonus drone keeps its freeze") is
true only without a route.
**Task:** t10.

### 7. "Only bodies that answer `is_laser_blocking()` with false are burned" is false
Stated in 5.1, in the owner summary ("hurts only …") and as a trap ("cannot be burned"). `beam_behavior.gd` casts one ray and looks at the **first** body only. If that one answers
false, the beam runs its full 1,200 px and burns everything within 12 px of the line, ordinary ships too. Run in the engine, one second of fire at 30 `beam_dps`:

| In the line, near to far | Health before → after |
|---|---|
| Fighter | 60 → 60 |
| Defense Turret, Fighter behind it | 90, 60 → 39, **9** |
| Fighter, Defense Turret behind it | 60, 90 → 60, 90 |

The main finding stands: a plain ship hit first takes nothing. The rule as worded would go into `projectiles`, `discrepancies.md` and the report as truth.

**Fix.** Word it so: "the beam stops at the first solid ship and does not hurt it; an ordinary ship is burned only when it stands behind something the beam passes through (a fixed structure, the
Heavy Gunship, a Ram Corvette without plates)". Correct 5.1, the summary, `2-research.md` section 3 and audit C3.
**Tasks:** t4, t24 (report).

## Minor

8. **t24 gets only t23's report.** It depends on t23 alone, but its report needs what each task dropped, corrected and could not confirm. Let it depend on t1-t23, or have each task write
   those three lists at the end of its `migration/<key>.md`. (t24)
9. **`tests/README.md` → *The documentation check* (1251) lists what the test fails on.** Section 3 does not name it, so it is out of date after t1. Add it to section 3 and to t1's
   criteria. (t1)
10. **t9 is two pages and the largest comparison:** 34,400 characters of old text, two pages, two bullets, a roster table, about ten `HAZARD.md` files, on sonnet without a review.
    Better two tasks: `hazards` (with the roster table and bullet 236) and `wrecks_and_cover` (sight, going round cover, hull crushing, bullet 253), and divide its `AREAS`. Phase 2
    handled tasks of this kind, so this is advice. (t9)
11. **The difficulty table is not all in `FACTORS`.** `accuracy` is a formula beside it (`enemy_difficulty.gd` 125-128, `ACCURACY_EASY_FACTOR`, `ACCURACY_HARD_BONUS`).
    5.16 and the criterion name only `FACTORS` and `GLOBAL_FLOORS`, so the row would be missed. (t19)
12. **"Bait a salvo into an escort"** (roster 58-62) is in t4's area, but 5.1 does not say where it goes. The audit says the Missile Corvette's `ENEMY.md`; the rule fits `projectiles` →
    friendly fire. Name one. (t4)
13. **5.9: "`RamCycle.Params` has no defaults"**: `min_length` has one, 0.0 (`ram_cycle.gd:56`). Say "all but `min_length`". (t12)
14. **Section 4.3 calls four pointers "false alarms".** The one in `level_1_budget.tres` is a real dead pointer, which t16 repairs. Three are false. (t2, t3, t16)

## Checked and correct

- **Coverage:** every line of `assault.md`, `global.md`, `PROJECT.md`, `BULLET_POOL.md`, the internals page and `RACE_HAZARDS.md` has exactly one owner in `AREAS`; `open_space.md` 249-359 too.
  No line has two owners. The free lines are the hub's flight, mission select and the roster's per-enemy part, all out of scope.
- **Line ranges** of sections 4.1, 4.2 and 5: each begins and ends at the block it names, at commit `01e09660`.
- **All 25 *Conventions* bullets** have one owner, in the plan and in `AREAS`. All 13 rows, the 3 rules without a row and the five discrepancy subjects of scope item 4 have a task.
- **`planSections`:** every listed heading exists, and every audit section named exists. No task needs a section it lacks, except as in finding 4 (t19). "For every task" is 37 lines.
- **Dependencies:** apart from 4 and 8, no task uses a page or heading made by a task it does not depend on; later pages are named in backticks. Phase 1 and 2 commits show the board runs tasks one after
  another, as section 8 assumes.
- **Bullet pool (5.2):** all five corrections; both comment lists match the code; `racer_weapon.gd` is right, no race container is in the group.
- **5.1:** torpedo 120, `shot_detonates` in `chain_mine.tscn`. **5.3:** no contact `HitBox` on either player ship, one on the Ally Fighter; `EnemyModule` applies a `DefenseProfile`; three ships armoured for life;
  all three undecided points.
- **5.6:** the six missing ships and their values; the Gunship's solid hull; `pulse_damage()` reads two groups. **5.7:** `pulse_lock_seconds` 1.0 on Very Hard; the Ram's immunity; the Power Source.
- **5.9** two drivers; **5.10** `can_be_repaired()`; **5.11** `ALLY_DESTROYED` is posted and never read.
- **5.12:** 10 s and 240 s; the order of the 3.5 s wave and its spent delays; `level_seed` unread. **5.14:** ten configs, the snapping multiplier, the sixth signal, the window that runs on in a pause (from reading).
- **5.16:** the ships that take the chosen level; the Sniper's Hard values; 25 `ShipConfig` classes without fixtures. **5.17:** `notify_damaged()`. **5.18:** the site's turrets and both towers are scene children; four "last brain" sentences.
- **5.19:** 2 s restart, `cruise_factor`, speed streaks, no pause menu, GAME OVER on lost hull (from reading).
- **Tests that read documents:** only `test_docs_integrity.gd` and `test_enemy_docs.gd`; the plan names both and the headings they pin. `_tables()` and `_one_link` exist. The new check can fail and has edge cases.
- **Standards:** no conflict with `documentation.md`, `gdscript.md` or `CLAUDE.md`. The change of "split last" to "split first" and the wider home of shared components are both said openly and are in `DECISIONS.md`.
- `check_migration.py` cannot do this job (its source is the old `CLAUDE.md`), so a new script is justified. Alternatives are discussed, tradeoffs stated.

## Not checked

- The research's web sources were not opened.
- The audits' value tables, patrol tables and message table were only sampled.
- Whether each `ENEMY.md` already holds the text that is to be dropped; the plan leaves that comparison to the tasks.
- The size estimates after the split, and the gate's time. `/agent/verify.sh` was not run.

---

# Plan review, round 2

VERDICT: CHANGES_REQUESTED

The revision is good work: 12 of the 14 earlier findings are resolved, and the scripts now find what they missed before. Two points remain. One is a false
statement about the Mining Laser, in the owner summary and in the text a task is told to copy. The other is a way for `check_move.py` to print `ok` while a
trap is gone. Both are small repairs (a few sentences, two lines of script). The pages, the order and the task list can stay as they are.

Method: scripts were run in a clone under `/tmp`. There I really split `assault.md` and then `global.md`, committed after each, and went on with parts of t6,
t11, t13, t15 and t17. The Mining Laser was measured in Godot in a copy of the project. Nothing in the repository was changed except this file.

## The 14 earlier findings

| # | State | Evidence |
|---|---|---|
| 1 lost table values | resolved | the 13 deleted hazard rows plus header, and the changed values of 6 rounds and 5 rockets, are listed row by row. Rest: a row under 25 characters without a digit is not seen, for example five rows of the roster's action table (913-922) |
| 2 record too easy | resolved | home `e` is refused; a row ends at its paragraph; `all` names each missing record; covered sentences are printed. An honest record for one bullet of t6 needed one correction, with a clear message |
| 3 conditions of t2, t3 | resolved | after a real split `list` was empty, although 38 pointers had got a new page name. One pointer with a new wording gave one row, then `moves: ok` |
| 4 text shared by tasks | **partly** | records are read together, line 1527 belongs to t10, and the cut of 9-136 makes t15 report its text (44 pieces). But an earlier task's row now hides what a later task removes: blocking 2 |
| 5 `pointers.py` | resolved | a new untracked page is read, a pointer to a missing page is reported, a deleted page does not crash it |
| 6 EMP Blast | resolved | every other thing in group `enemies` has a brain, a route or its own `answers_emp()`. Only the Power Source is left |
| 7 Mining Laser | **partly** | right for turrets and the Gunship, wrong for the Carrier and the two bosses: blocking 1 |
| 8 closing task's sources | resolved | three lists at the end of each record; the script demands the headings |
| 9 test guide | resolved | section 3 and t1 |
| 10 hazards and wrecks | resolved | t9 has 22,800 characters, t9b 11,700. No line has two owners or none |
| 11 row for aim | resolved | formula and constants agree with `enemy_difficulty.gd` 125-128 and 350-352 |
| 12 bait a salvo | resolved | section 5.1 and a criterion of t4 |
| 13 ram settings | resolved | `ram_cycle.gd`: only `min_length` has a default |
| 14 false alarms | resolved | four lines, three of them false |

## Blocking

### 1. The Mining Laser does not burn a ship behind a Carrier or a boss
**Where:** `3-plan.md:13` (owner summary: "the parts of large ships, and it passes through these, so an ordinary ship standing behind one of them is burned too"); `3-plan.md:274`,
second row of the table in 5.1 (hulls of the Carrier and the bosses: "runs its full 1,200 px, whatever comes after", "ordinary ships behind it too"); the same in `2-research.md`
section 3 and `audit/combat.md` C3 ("boss parts … passes through these").

**Evidence.** These three hulls have `collision_layer = 0`, so the ray does not meet them. It goes on to the next solid body. An ordinary ship behind is then the **first** body: it stops
the beam and takes nothing. Run in the engine, one second of fire with `mining_laser.tres`, Fighter 400 px behind, the same result in both modes:

| In front | Fighter behind it | The beam ends |
|---|---|---|
| Space Fortress, Carrier, Dreadnought | 60 → **60** | at the Fighter |
| Defense Turret | 60 → 39 | at full length |
| nothing | 60 → 60 | at the Fighter |

The table also contradicts itself: it says the ray does not meet these hulls, and then treats them as the first body. Section 5.1 orders "Write the rule so", so t4 would put it into
`projectiles` and `discrepancies.md`, and t24 into the report. The owner decides about the repair from this summary.

**Fix.** Take the three hulls out of the second row and add a third: "The hull of a Carrier, Space Fortress or Dreadnought: not solid, does not count. Open parts on the line are burned, and the
beam goes on to the next solid body, which decides as above. An ordinary ship behind such a hull stops the beam and is not hurt." In the summary, say that the beam runs on behind a fixed structure,
a Ram Corvette without plates and the Heavy Gunship; a ship behind a Carrier or a boss is not hurt. Correct the research and audit C3 too. `DECISIONS.md`, 5.20 and the criterion of t4 are right.
**Tasks:** t4, t24.

### 2. An earlier task's row hides what a later task deletes
**Where:** `check_move.py:203-218`. A row covers the gone sentences behind it in its paragraph, also when it stands in **another** task's record and the sentences were removed later. The block
*To read* prints only rows of the running task (`:214`), so nothing shows it.

**Evidence.** In the order t2, commit, t3, commit, t11: t3 has to write a row for `PROJECT` 175, because the pointer "*Destructible parts of a large enemy*" names a heading that gets a new name. Then I removed
t11's bullet and left out rows for lines 176 (the flush-edge rule for part hurtboxes, a trap) and 179. `check_move.py t11`: `moves: ok (12 rows, 3 records)`; neither line is under *To read*.
The same with t2's row for `assault` 665 and t13: a whole paragraph gone, an empty record for t13, `moves: ok`.
`list` still prints the sentences, but "You are done when … prints `moves: ok`" is then false. The places are known: pointers that t2 and t3 must reword stand before other text in `assault` 137
(1,361 characters follow), 429 and 665, `global` 214, `PROJECT` 175 and others.

**Fix.** In task mode a row of another record covers only the sentence it quotes, when this change removed the rest. Tried in the clone, after `size, row = 0, starts.get(i)`:

```python
    if row and i not in starts and row[0] != task and mode != "all" and f" {words(sentence)} " in before:
        row = None  # an older record's row does not cover what this change removes
```

Lines 176 and 179 are then reported; the finished records of t2 and t3 still print `ok`. Say it in section 2 and add the case to "was tried".
**Tasks:** t4-t23.

## Minor

3. **t1 and t24 have no key in the script.** *For every task* orders a record for "your key" (`3-plan.md:53`), but `check_move.py t1` prints only its help, and a `migration/t24.md` makes `all` fail ("no task of this epic").
   Say: t1 needs no record; t24 writes the rows of its repairs into `migration/t23.md`. Give t24 section `2` as well, which holds the form of a row. (t1, t24)
4. **The search for phase numbers in headings misses six of them** (`3-plan.md:246`, also `:523`): it looks for "Phase", but the headings in `global.md` 299, 355, 390, 436, 458, 1002 say "phase". Use `grep -i`. The table in 4.2 already gives
   their new names. (t3, t23)
5. **t4's criterion "Each page has exactly one row under *Gameplay systems*"** covers three pages, but `ROUNDS.md` and `ROCKETS.md` belong under *Enemy weapons*. Write "`projectiles` has". (t4)
6. **The new rule *On this page* is broken by its own example:** `scoring.md` has 346 lines and no such line, and no task adds it. Let t1 add it. (t1)
7. **Lights of the bosses.** Audit 2.3 lists Fortress and Dreadnought under "No light". Their hull has none, but their parts do (`NO_LIGHT` in `test_state_light_sizes.gd`: "its parts' lights are the cue"). Say so in 5.4, or the page tells the player
   something false. (t7)
8. **The documentation skill** says in step 4 "Never add a bullet under its *Conventions*" (`SKILL.md:54`). Section 6 names only step 5. After t23 that heading does not exist. (t23)

## Checked and correct

- **`AREAS`:** counted again after the revision. No line has two owners; the free lines are *Player ship*, *Autoloads*, *Ship menu*, the hub's flight, mission select and the roster's list of ships. t9, t9b, t10 agree with sections 5.6, 5.7, 5.20.
- **Effort:** 39 to 216 sentences per task in 15 to 123 blocks. An honest record is long, but not absurd.
- **Later changes:** a renamed heading that an older record names is reported to the task that renamed it. An edit of another epic, once committed, does not disturb a task. After the internals page is deleted `check_migration.py coverage` stays
  `ok`; removing *Conventions* breaks a handful of phase 2 rows, and correcting them is allowed.
- **`tasks.json`:** 25 tasks, valid keys, no missing dependency, every `planSections` entry is a heading. t9b fits after t9. The counts in the criteria (wrong statements, open points, traps) agree with the sections. Types and sizes are in the allowed values.
- **Scope:** all 13 rows, the 3 rules without a row, the 25 bullets, the discrepancy subjects, entry points, records, check and lookup have a task. The 15 new undecided rows add up. The files that name the internals page are all listed.
- **Values compared with configs, scenes and code:** notice, let-go, time limit and exit speed of all families; hazard and wreck values with the six missing ships; enemy shields; ram, reinforcement and phase settings of the four large ships; ten hazard and mine
  values; factors, hub numbers per difficulty and the switch table; the 16 patrols (place, sight, threat) and the 13 random groups; all eight messages with sender, life and reader; race speeds, pads, bumps and placed pieces; colours and who goes white; the cover table for player bullets,
  Sniper Shot and enemy rounds; what the sideways roll stops.
- **Tests and standards:** the new check fits the existing functions and its cases can fail. No conflict with the writing rules or `CLAUDE.md` except point 6.

## Not checked

- How the board picks a section by number: whether `5.1` also brings `5.10`-`5.19`, and `5.2` also `5.20`. The code is not in this environment.
- The lint table, budget numbers, Level 1's variants and most of its wave times; route actions per family; the hub's clearance numbers.
- The rows that come from reading only (pause during a challenge, GAME OVER in the race) were not run.
- Whether each `ENEMY.md` already holds what is to be dropped; the plan leaves this to the tasks.
- Sizes after the split, the gate's time and `/agent/verify.sh`. The research's web sources.
