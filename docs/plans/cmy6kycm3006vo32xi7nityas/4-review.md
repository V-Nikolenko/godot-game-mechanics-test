VERDICT: CHANGES_REQUESTED

The design is good and most of the plan is exact. Two things must be fixed before work starts. The only automatic check on
the move accepts a record that says nothing. And the coding standards would state facts that the code contradicts. Both
fixes are short. The other eight findings are small.

## Findings

### 1. Blocking: the migration check passes without any real work (3.1, 3.2; t1, t3–t11, t13, t15)

**Problem.** Losing knowledge is the main risk of this epic. `coverage` is the only automatic check against it, and every
migration task has it as an acceptance criterion. It only asks whether some row names the line.

**Evidence.** I took the script out of section 3.2 and ran it with made-up records.
- One row `| 1-611 | everything | already there | docs |` gives `lines without a row: none`, exit code 0.
- One row for line 129 is enough for its 6,538 characters. The same is true for line 271 (6,487 characters).
- 36 lines are longer than 700 characters. Together they hold 53,149 of the 117,452 characters. For almost half of the file,
  "every line has a row" says very little.
- Section 3.1 step 5 asks for "a row for each group" of facts, but nothing checks it.
- `stays` is meant for t13 only, but the script accepts it in every record.
- The `names` command cannot replace this. It misses every fact without a backticked name, and by the plan's own words a found
  name proves nothing. The samples come late: two rows per record in t13, 20 facts in t15.

**Fix.** Let `coverage` also check how much text one row stands for. I tried this and it works:
- a row for more than one line may cover at most 1,500 characters of source text;
- a line needs at least `ceil(length / 700)` rows (line 129: 10, line 128: 5, line 127: 2);
- `stays` is allowed only in `entry_page.md`.

```python
# beside `covered`:
rows = [0] * (len(source) + 1)
# instead of `covered |= numbers(cells[0])`:
span = numbers(cells[0])
if len(span) > 1 and sum(len(source[n - 1]) for n in span) > 1500:
    sys.exit(f"{record.name}: one row for too much text, split it: {row[:120]}")
covered |= span
for n in span:
    rows[n] += 1
# at the end (import math):
thin = [n for n in sorted(wanted & covered) if rows[n] < math.ceil(len(source[n - 1]) / 700)]
print("long lines with too few rows:", thin or "none")
sys.exit(1 if missing or thin else 0)
```

With this, the `1-611` row fails, one row for 129 fails, and `56-60` plus `61-70` still pass. Change the text of 3.1 step 6 and
the acceptance criteria to match: both outputs must be `none`.

### 2. Blocking: the coding standards would hold false facts and hidden new rules (2.1, summary choice 2; t1)

**Problem.** Section 14 of the standards is to be copied from the plan, "count again only if a number looks wrong". Some numbers
are wrong, and two rules the code breaks are not in the table. The owner is also told that exactly five rules are new.

**Evidence** (measured on the 455 game scripts):

| The plan says | True today |
|---|---|
| "1,162 lines are longer" than 100 characters | 5,651 lines are longer (5,945 if a tab counts as 4). 1,162 is only the lines that are **not** comments, with a tab as 4. Most of the long lines are comments; 2,957 lines are over 120 |
| "5 connections by name" | 10. Five more use `connect(&"died", …)`, for example `twin_laser_pair.gd:141`, `encounter.gd:166`, `mission_hud.gd:79`, `dreadnought_brain.gd:471` |
| Section 7: no `create_timer()` "decides anything in a brain or a level" | `skill_challenge_runner.gd:46` ends a skill challenge of level 1 with `create_timer(challenge.duration)`. Not in the table |
| Section 2: no `get_parent().get_parent()` | `global/components/armor_plate.gd:147` does it. `1-context.md` section 5 knows this, the table does not |
| Section 9: typed `Dictionary[..., ...]`, shown as existing practice | no game script uses a typed `Dictionary`, not one |
| Section 4: "a function over 50 lines, look again" | in no document today. It is a sixth new rule without a mark |

The owner is asked to accept the 100-character limit without knowing that the real habit is much wider.

**Fix.** Correct the numbers, and write how they were counted. Add rows for the skill challenge, `armor_plate.gd` and the typed
`Dictionary`. Mark the typed `Dictionary` as `(Godot)`. Either mark the 50-line hint as `(new)`, so there are six, or drop it;
then make the summary, 2.1 and t1's acceptance criterion say the same number. Give the owner the real line-length number in
choice 2. If comments may be longer, say so in the rule.

### 3. Minor: the rule about a script that uses its own class is too wide (2.1, section 11 of the standards; t1)

**Problem.** The plan ends the rule with "leave the type out or use the base type" and tells t1 to state it "as those files show it".
The comment in `enemy_mine.gd:219-220` says it as a law for every script. As a general rule this is wrong and fights with section 9.

**Evidence.** Many scripts use their own class as a type, and the gate, which fails on a leak, lets them pass: `fighter_brain.gd:313`
(`Array[FighterBrain]`) and `:1584` (`as FighterBrain`), `enemy_rocket.gd:360` (`Array[EnemyRocket]`), `wreck.gd:342` (`Array[Wreck]`).

**Fix.** Say: using the own class as a type is normal. Only when `scripts/check-test-leaks.sh` reports a leak, leave the type out, as
`enemy_mine.gd` does.

### 4. Minor: t2 has an acceptance criterion that its section does not cover (5.4, 5.3 step 6; t2, t13)

**Problem.** t2 must reach "No skill cites `CLAUDE.md` or `PROJECT.md` as the home of a convention". Section 5.4 names only two skills.
A third one breaks the criterion, and that change is given to t13.

**Evidence.** `.claude/skills/pixel-art-generation/SKILL.md:194-195`: "Never pre-multiply … per `CLAUDE.md`". Plan 5.3 step 6 gives it to t13.

**Fix.** Move this one line to 5.4 and out of 5.3. The standards page exists by then.

### 5. Minor: t14's check command does not work as written (5.5; t14)

**Problem.** The criterion says "`git check-ignore` confirms both paths". Git does not report a path that is still in the index, and
these stay in the index because the agent does not commit.

**Evidence.** In a clone in `/tmp` I did exactly the steps of 5.5. The four ` D` lines and ` M .gitignore` appear as promised. But
`git check-ignore -v .claude/settings.local.json .claude/worktrees` prints nothing, exit code 1.

**Fix.** Write `git check-ignore --no-index -v .claude/settings.local.json .claude/worktrees/x`; that works. Two hints for the same task:
- Name the three folders in full in `rmdir`. Claude Code stopped my first command, which used `cd` and `worktrees/*`, as dangerous.
- `tools/codegraph/README.md:51-52` also describes the hint about long pages. Update it with the hook.

### 6. Minor: more texts still say that the gate passes on a leak (4.10; t11)

**Problem.** 4.10 lists three texts. There are two more, and the common rules forbid touching one of them.

**Evidence.**
- `tests/unit/test_ship_turn_controller.gd:9-12`: "the gate would print GATE PASS on a leaking suite". *For every task* allows
  comment changes only in tests "that cite `CLAUDE.md`".
- `tests/README.md` → *Checking for leaks* begins with "they match none of `/agent/verify.sh`'s `FATAL` patterns" and corrects itself
  only in brackets. The plan calls this section right.

**Fix.** Add both to 4.10. In *For every task*, allow comment corrections in tests for a text this epic corrects.

### 7. Minor: small errors in the new `CLAUDE.md` (draft, 5.3; t13)

- "The module pages and `tests/README.md` are 80–220 KB" is wrong for two of them: `infiltration.md` has 14 KB and `shell.md` 8 KB.
  Name the four long ones: `assault.md`, `global.md`, `open_space.md`, `tests/README.md`.
- The old file says to **switch** when you are on another branch, and not to start committing there (lines 532–533). The draft only says
  "check". Add "if you are elsewhere, switch first".

### 8. Minor: t1 cannot check "every area of the idea's section 5" (2.1, 1.2; t1)

**Problem.** Section 1.2 says that 2.1 lists each area. It does not, and t1 is not given 1.2. The area *Reusability and extensibility of
gameplay systems* has no heading that names it; it is only partly in sections 3, 11 and 13.

**Fix.** Put a short list into 2.1: the twelve areas and the heading that covers each. In section 3 or 11 add how this project extends a
system: a new behaviour opts in by answering a question by method (`is_high_impact()`, `stops_enemy_rounds()`), and enums only grow at the end.

### 9. Minor: "never re-save scenes in bulk" hides what Godot advises (2.1 section 1; t1)

**Evidence.** The 4.6 upgrade page, which `2-research.md` cites, suggests *Project > Tools > Upgrade Project Files* and one commit, to
avoid large differences later. The research does not say so.

**Fix.** Keep the project's rule, but add one sentence: Godot suggests one upgrade commit; that is a separate decision for the owner,
never a side effect of another task.

### 10. Minor: one entry in the map of documents becomes wrong (2.3; t1)

**Evidence.** `docs/README.md:19` says that `PROJECT.md` answers "How is the code built, and which conventions hold?". After t1 the
conventions are in the new page. 2.3 only adds a row.

**Fix.** Change that row to "How is the code built?".

## What I checked and found correct

**Script and areas**
- The script runs as written from the repository root. It finds its records beside itself, skips rows such as `P85` and `new`, reads
  escaped pipes, and stops on an unknown fate.
- The eleven areas cover lines 1–611 exactly once. The character counts of 3.3 are right. All "Names" counts are right: 3, 24, 17, 3, 7, 20, 5,
  7, 14, and 0 for t1. No range cuts a code span in half.
- I compared every line range of 2.2 and of the tables in section 4 with the source. All are right. 20 bullets move in t1, the *Testing* bullet in
  t11 (21 of 46), and 25 stay.

**Names, links and tests**
- All documents, helpers, tests and headings I looked up exist, including `### Both modes`, `_living_docs`, `ARCH_DOCS`, `DOC_NUDGE`, and lines 188, 195
  and 260 of the skills.
- The draft has 95 lines and 6,617 characters. All its links work today, except those to `gdscript.md`, which t1 creates with the right headings.
- No game script or helper script cites `CLAUDE.md` or `PROJECT.md`. The ten tests in 5.3 step 6 are the full list.
- No test reads the content of `CLAUDE.md` or `PROJECT.md` except the link check. No step breaks that check midway: pages that do not exist yet
  are in backticks, and `## Conventions` stays, so the link in `game-reference.md` keeps working.
- The skills have 45 links and none is broken, the vendored `pixellab` skill included. So t12 meets no surprise there.
- Every folder in the patterns of 5.1 exists, so the validator of 5.2 accepts them all. `dialog/` has no script today; that does no harm.
- The two traps called missing in 4.4 are really in no living document. `assault.md` names neither `SEEDED` nor `EXEMPT`.

**Facts**
- Right as stated: 455 scripts, 30 over 500 lines, the largest with 2,360, 36 of 201 scenes with unique ids, 21 file names, about 20 `global/`
  scripts, about 600 phase mentions, 156 and 282 plain collections (variables and parameters only).
- `duplicate(true)`, `duplicate_deep()`, and `class_name` before `extends` agree with Godot's documentation and with the code.
- The sources I opened support the research: the AGENTS.md study, Claude Code's memory page, Godot's 4.6 upgrade page.
- `claude -p` with the hook behaves as 6.3 describes. It listed only `CLAUDE.md`.
- Who pushes: the last commits were made by the board's user and `origin/agent/auto-dev` is at the same commit. The change is given to the
  owner as choice 4.
- The three folders: two commits do not exist here, the third is in `main`. `git submodule status` fails today and works after the change.
  Nothing in the project reads the settings file.

**Fit**
- The plan follows the idea's `DECISIONS.md`. The one change, the home of code rules, is explained.
- The three open tasks of the weapon-loadout epic stay valid. Their plan names only the skill, `tests/README.md` and the UID rule, and all stay.
- Dependencies are right. t3–t11 edit the same pages, but tasks run one at a time. t12 waits for all of them. t14 may run at any time.
- Complexity is acceptable. t1 and t11 are the largest. Both can continue from their records after a break.

**`planSections`, task by task**

| Task | Sections | Could it be built with just these? |
|---|---|---|
| t1 | 2, 3, 4.1 | Yes, after findings 1, 2, 3 and 8 |
| t2 | 5.4 | Yes, but one acceptance criterion needs finding 4 |
| t3 | 3, 4.2 | Yes |
| t4 | 3, 4.3 | Yes |
| t5 | 3, 4.4 | Yes |
| t6 | 3, 4.5 | Yes |
| t7 | 3, 4.6 | Yes |
| t8 | 3, 4.7 | Yes |
| t9 | 3, 4.8 | Yes |
| t10 | 3, 4.9 | Yes |
| t11 | 3, 4.10 | Yes, with finding 6 added |
| t12 | 5.1, 5.2, 6.1 | Yes |
| t13 | 3, 5.2, 5.3, 6.2 | Yes |
| t14 | 5.5 | Yes, with the command of finding 5 |
| t15 | 3, 6.3, 8 | Yes |

All these headings exist.

## What I could not check

- The board's own prompt and how it stages files. I saw only the result in git.
- Whether a scoped rule loads in this project. I relied on the test in the research; t15 checks it.
- The full gate and its time. I was asked not to run it, and I ran no Godot test. The link results come from my own copy of the check in Python.
- Each single fact of the old file. I checked ranges and a sample of traps.
- Whether agents work better with the shorter file. Nobody can test that before.

---

# Round 2

VERDICT: APPROVED

Both blocking findings of round 1 are fixed. I ran the new check on the move with careful and with lazy records; it does what the plan says.
I counted the numbers for the coding standards again, and they are right. One sentence that is new in this version is false (finding 1). It is
small and easy to correct, best in the plan before t1 starts. None of the findings below stops the work.

## The ten findings of round 1

| # | Status | How I checked |
|---|---|---|
| 1. The check accepts an empty answer | Resolved | I took the script out of 4.1 and ran it. A split of the whole file at sentence ends (523 rows, eleven records) is accepted, except two passages that really are over 1,000 characters. One row for line 47, a wrong quote, a page or heading that does not exist, and a misplaced `stays` all fail, with a clear message. What is left: finding 3 |
| 2. Wrong numbers, a hidden rule | Resolved, one new error | Counted with my own script: 450 scripts, 65,857 lines, 901 code lines over 100, 2,700 comment lines over 120, 5,629 together, 30 scripts over 500 lines, 10 connections by name, 14 and 21 files, 8 lines with `!` or `&&`, 30 untyped places, no typed `Dictionary`. Exactly five rules carry `(new)`. The new error is finding 1 |
| 3. Own class as a type | Resolved | `3-plan.md:164`; the examples are at `fighter_brain.gd:313` and `wreck.gd:342` |
| 4. One skill in the wrong task | Resolved | It is in 5.4 now and gone from 5.3. A search of the skills finds no further place |
| 5. `git check-ignore` | Resolved | With `--no-index` it names a line for both paths (tried in an empty repository). Full folder names and the README of the code graph are in 5.5 |
| 6. Texts about leaks | Resolved | All places in the table of 4.10 exist and say what the plan claims. My search found no other one in tests, scripts or living documents |
| 7. Draft of `CLAUDE.md` | Resolved | The four long files have 90 to 217 KB, and "switch first" is there |
| 8. List of areas | Resolved | All twelve areas of the idea are in the table of 2.1, each with a heading that exists |
| 9. Saving scenes again | Resolved | One sentence in section 1 of the standards |
| 10. Map of documents | Resolved | 2.3 changes the row |

## New findings, all minor

### 1. The states of racers do not run on drawn frames (2.1, sections 7 and 14 of the standards; t1)

**Problem.** The new row of section 14 says: "`StateMachine` calls `process_physics()` from `_process`, so the states of players **and racers** run on
drawn frames". That is true for the player only. Section 7 also says that racers use `StateMachine`. The acceptance criterion asks for all 14 rows, so
the error could be copied.

**Evidence.** Racers have their own class, `RacerStateMachine` (`assault/scenes/race/core/racer_state_machine.gd:4`). `RaceShip._physics_process` calls its
`tick()` (`race_ship.gd:102-103`), so racers run on the physics tick. Only the two player scenes use `state_machine.gd`.

**Fix.** Section 7: "The player: `StateMachine`; racers: `RacerStateMachine`; one `State` per file." Section 14: "the states of the player run on drawn frames".
Two smaller points for the same table:
- The death of both bosses ends on a `Timer` node (`space_fortress.gd:116-119`, `dreadnought.gd:127-130`), and the level waits for it. The rule in
  section 7 excludes that, and the table does not name it. Add it.
- I count 162 plain `Array` and 288 plain `Dictionary` types for variables and parameters, not 140 and 260. Say what was counted, or use these.

### 2. The script refuses headings of `PROJECT.md` that exist (4.1, `home_problem`; t5–t7, t13)

**Problem.** The script pairs every `**` it meets. The path `tests/**/` in `PROJECT.md:355` is one lone `**`. After it, all pairs are shifted. The plan
allows `already there` to point to the bullets about single systems in `PROJECT.md`, and five of them stand after that line.

**Evidence.** `PROJECT.md → Hazards (enemy rework phase 6)` gives "no heading or bold opening", although it is there (line 440). 33 bold openings of this file
are refused. After t11 deletes the *Testing* bullet they are accepted. The reverse can happen too: words from normal text are accepted before t11 and refused in
t13. t12 can cause the same in `tests/README.md` if it writes one pattern such as `tests/**` there.

**Why it does not block.** `PROJECT.md → Conventions` is accepted, and so is any `#` heading.

**Fix.** In the script, before `places`:

```python
body = re.sub(r"`[^`\n]*`", lambda m: m.group().replace("*", ""), docs[found[0]])  # a glob is not bold text
```

and use `body` in both `findall` calls. I tried this: all 33 are accepted, nothing else changes. Without the change, add one sentence to 3.1: "In `PROJECT.md`
name the heading *Conventions*."

### 3. A lazy record is still cheap with the fates `history` and `wrong`, and the samples do not look there (3.1, 5.3 step 4; t13)

**Problem.** For these two fates the script accepts any word as home. For the others it accepts a place of one letter.

**Evidence.** A generated record with `history | x` for the whole file left one message, for a badly cut quote. The same with `global.md → e`. The plan is honest about this
limit (3.2), but step 4 says to sample "preferably traps with the fate `already there`". A fact wrongly called history would be found by nobody.

**Fix.** In 5.3 step 4: "and read every row with the fate `history` or `wrong` once: is there still an instruction in it?" If the script is changed for
finding 2, also ask for a place of at least 3 characters.

### 4. Three small rules of the record are not written down (3.1 step 5; t1, t3–t11, t13)

An honest agent will meet these. The messages lead to the answer, but one sentence each saves time.
- A sentence that begins with its last word on a line ("The", "It") cannot be quoted, because 8 characters are needed. Begin the row on the next line. 11 of
  507 sentence starts have this.
- Fate and `CLAUDE.md` are written without backticks. The table in 3.1 shows them with backticks, and the script refuses that.
- `;` separates two homes, so a heading that contains `;` is quoted only up to it (for example `Parts` in the documents of the heavy ships).

### 5. The check of the hint about long pages works only twice per session name (5.5; t14)

**Evidence.** `claude_hook.py` counts hints per `session_id` in `/tmp` and stops after two (`NUDGES_PER_KIND`, line 27). A third try with `"session_id":"t14"` prints
nothing, which looks like an error.

**Fix.** Use a new name for each try.

## What I checked and found right

- **Areas.** The eleven areas cover lines 1–611 once each. The character counts and the numbers of names in 3.3 are right.
- **Homes.** Every page and heading that section 4 names is accepted by the script. The others I tried were my own guesses. Skills work as homes for t13. The
  script reads the old file from the commit, so it still works in t15 after `CLAUDE.md` is replaced.
- **Difficult input.** Wrapped lines, table rows, `\|`, code blocks, `…` at the end of a quote, list signs, bold text across a line end and several homes work.
  Rows of other records on neighbouring lines do no harm.
- **Other new facts.** `skill_challenge_runner.gd:46`, `mine_wake.gd:33-34`, `armor_plate.gd:147`, the last fallback of `BulletPool`, `ScrollController`, `ScoreTracker`,
  the global random functions in the player's weapons, 20 scripts of `global/` that name mode code, and 36 of 201 scenes with ids are right. No game script uses `/root/`.
- **Draft of `CLAUDE.md`.** 96 lines, 6,699 characters. Every link works today, except those to `gdscript.md`, and t1 creates the headings they need. I
  compared it with lines 1–45 and 530–611 of the old file: no instruction that every session needs is missing.
- **Citations.** The ten tests of 5.3 step 6 are still all tests that cite `CLAUDE.md` for a rule.
- **Tests.** The planned rows can fail and have their boundary cases on both sides. The size row fails on the old file.
- **Files under `.claude/rules/`.** An agent started like the board's runs can create them (tried in `/tmp`).
- **Decomposition.** Dependencies and sizes are right. t1 and t11 are the largest; the record shows where to continue after a break.

**`planSections`, task by task.** Every number exists as a heading. Each task also gets *For every task*.

| Task | Sections | Could it be built with just these? |
|---|---|---|
| t1 | 2, 3, 4.1 | Yes; the table of areas is in 2.1 now. Correct finding 1 |
| t2 | 5.4 | Yes; all four skill files and the closing search are there |
| t3 | 3, 4.2 | Yes |
| t4 | 3, 4.3 | Yes; the eleven traps are listed there |
| t5 | 3, 4.4 | Yes |
| t6 | 3, 4.5 | Yes |
| t7 | 3, 4.6 | Yes |
| t8 | 3, 4.7 | Yes |
| t9 | 3, 4.8 | Yes |
| t10 | 3, 4.9 | Yes |
| t11 | 3, 4.10 | Yes; the table of texts about leaks is there |
| t12 | 5.1, 5.2, 6.1 | Yes |
| t13 | 3, 5.2, 5.3, 6.2 | Yes; the draft is a file it is pointed to |
| t14 | 5.5 | Yes |
| t15 | 3, 6.3, 8 | Yes |

## What I could not check

- The full gate and any Godot test. I was asked not to run the gate; links and counts come from my own scripts.
- Whether rules load in this project, and what `claude -p` prints. I relied on the research and round 1; t15 checks it.
- The board's own prompt, and how it stages deleted files.
- Every single fact of the old file. I checked ranges, homes and a sample.
- Godot's documentation and the open tasks of the weapon-loadout epic. I did not read them again; round 1 did, and that part of the plan did not change.
