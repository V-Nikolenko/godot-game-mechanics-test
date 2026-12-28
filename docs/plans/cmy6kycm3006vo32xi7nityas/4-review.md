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
