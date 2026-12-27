VERDICT: CHANGES_REQUESTED

Round 1. The design is sound and its claims about the code are nearly all right. The link prototype, the rosters, the point values and the list of
old names all check out. Four things would still trip a task or leave a rule incomplete. Each needs only a small edit to the plan or `tasks.json`.

## Findings

### 1. Blocking: t1 must describe the index, but is not given the section that defines it. Task: t1

- **Checked:** `3-plan.md:137` (2.2 point 10), `3-plan.md:158-175` (2.4), `tasks.json` t1 `planSections` = 2.1, 2.2, 2.3.
- **Evidence:** Point 10 tells t1 to write "when to add, change or remove a row in `docs/game-reference.md`, and its four columns". The columns are
  named only in 2.4. So are the rules for the first backticked id, the exact text `not documented yet`, "one link", and links to a heading.
  `For every task` holds only the `not documented yet` part. t1 would have to guess the rest, and t4 would then build something different from the
  rules page. t6 links to that page, so the wrong version would be what the skill sends people to.
- **Fix:** Add `"2.4"` to t1's `planSections`. Or write the four column names and the id rule into 2.2 point 10.

### 2. Blocking: the rules page must name pages that do not exist yet, and its own link rule then fails t2. Tasks: t1, t2, t3, t4

- **Checked:** `3-plan.md:104` (table of homes), `:133` (point 6), `:134` (point 7), `:137` (point 10), `:112`, `:230`.
- **Evidence:** t1 writes `docs/standards/documentation.md`. That page must send the reader to `docs/discrepancies.md` (made by t3) and
  `docs/game-reference.md` (made by t4). Point 6 says: "relative Markdown links for documents, never a bare path in backticks". If t1 follows its
  own rule, the page has dead links. t2 runs next and checks every living document. It would be red on links the plan does not mention: the plan
  promises "exactly two broken ones", and t2 may only fix those two. If t1 uses backticks instead, the rules page breaks its own rule, and no task
  is told to repair it. The sentence at line 112 ("no row links to a missing file") covers `docs/README.md` only.
- **Fix:** Say it once in `For every task` or in 2.2: a page that a later task creates is named in backticks, and the task that creates it turns
  those names into links. Add that step to 2.9 (t3) and 2.4 or 2.8 (t4), or to their descriptions in `tasks.json`.

### 3. Blocking: the 30 KB limit does not fit the content the plan asks for. Task: t5 (and t4)

- **Checked:** `3-plan.md:160`, `tasks.json` t5 ("The whole page is at most 30 KB"), and the folders and lists in the code.
- **Evidence:** I built the rows with the real ids and paths, and typical link lengths for the module documents. Sections 2.5 and 2.6 give about
  143 rows, not 130 (62 in part A, 81 in part B). The size depends on the sentence length:

  | Characters per sentence | Page size |
  |---|---|
  | 55 | about 30.6 KB |
  | 71 (the plan's own sample row) | about 32.9 KB |
  | 85 | about 34.9 KB |

  This is an estimate, but it is above the limit even with very short sentences. Most of the bytes are paths, which the writer cannot shorten. t5
  would have to cut sentences or drop rows to meet an arbitrary number.
- **Fix:** Raise the limit to 40 KB in 2.4 and in t5, and say "about 145 rows". Or limit the sentence length and drop the byte limit.

### 4. Blocking: the location rule gives no home to missions, player characters, interactables and lore logs. Task: t1

- **Checked:** `3-plan.md:23`, `:119`, `:138`, `:414`; index sections `:201`, `:207-209`; the scope ("the directory structure, grouping and rule").
- **Evidence:** The rule says everything without a scene folder goes to `docs/game/<category>/`, and allows only `weapons`, `upgrades`, `pickups`
  and `systems`. Missions and destinations, lore logs and the information log fit none of these. The two player ships have a scene folder
  (`assault/scenes/player/`, `open_space/scenes/entities/player/`), but no file name is given for them. Section 6 defers *templates* for missions
  and player characters, but not their *location*. Only `DECISIONS.md` mentions the player characters' home, and nothing mentions the others. The
  index has a section for each of them, so the next phase's work list would contain rows with no place to go.
- **Fix:** Give each a home in the rule (for example a category `missions`, interactables and logs under `pickups` or `systems`, and a file name for
  player characters). Or list these four as undecided in the rules page and in section 6. Either is enough.

### 5. Minor: two status rules contradict each other for three missions. Task: t5

- **Checked:** `3-plan.md:215` and `:218`; `open_space/scenes/mission_data/planets/voeter_k05m/*.tres`.
- **Evidence:** Line 215 says infiltration missions are `Experimental`. Line 218 says all four Voeter K05M missions are
  `Implemented — placeholder`. Missions 5, 6 and 7 are `InfiltrationMissionResource` files that open `TestIsometricScene.tscn`, so both lines apply
  to them. The fourth, the assault one, names `res://assault/scenes/levels/level_1.tscn`, which does not exist. `Implemented` ("it runs in the
  game's code") is a poor fit there. t5's acceptance text says "the statuses named in the plan", so this needs one answer.
- **Fix:** Name the label per mission. For example `Experimental — placeholder, locked` for the three infiltration ones, and a separate note for the
  assault one saying that its level file is missing.

### 6. Minor: `## Stats` of the scoring page has no place for several numbers. Task: t8

- **Checked:** `3-plan.md:330-331`; `docs/scoring_guide.md`; `global/resources/score_config.gd`; `global/resources/skill_challenge_resource.gd`;
  `edelia_01_...tres`.
- **Evidence:** The plan keeps the skill challenges, star ratings and unlock by score, puts numbers only in `## Stats`, and says Stats "has two
  tables": the `ScoreConfig` settings and the base points. But challenge payouts are `clean_bonus` and `partial_bonus` (`SkillChallengeResource`).
  Star thresholds are `star_2_score` and `star_3_score`, and the unlock is `required_score`. All of these sit outside `ScoreConfig`.
- **Fix:** Allow a third table, "Values set per level or mission", with the setting for each.

### 7. Minor: the list of live links to the scoring page misses files this epic writes. Task: t8

- **Checked:** `3-plan.md:334`, `:144`, `:152`; a search for `scoring_guide` over the living documents.
- **Evidence:** For today's files the list is complete: `PROJECT.md:648`, `assault.md:968` and `:1338`, and line 4 of the internals page. But by then
  `docs/standards/templates/system.md` will name the scoring guide as its good example, because 2.3 says so. `docs/discrepancies.md` may link to it
  too. The check catches a real link, but not a path in backticks.
- **Fix:** Add both to the list, or tell t8 to search for `scoring_guide` in all living documents.

### 8. Minor: the list of what to keep from the old skill leaves out three items. Task: t6

- **Checked:** `.claude/skills/updating-project-docs/SKILL.md` against `3-plan.md:293-306`.
- **Evidence:** The plan says "keep all of it" and then lists the parts. Three are not in the list: the trigger for a changed **convention**,
  autoload or module boundary; the rule that pure tuning needs an update only when a document cites the value; and step 1's method
  (`tools/codegraph/q affected`, then search the module document for the class name instead of reading all of it). An agent working from the list
  would drop them.
- **Fix:** Name these three in 2.10.

### 9. Minor: a trap in the link reader. Task: t2

- **Checked:** `3-plan.md:228`; `docs/architecture/modules/global.md:1309`, which is `` [`../open_space.md`](../open_space.md) ``.
- **Evidence:** Inline code is removed first, so this link becomes `[](../open_space.md)`. A pattern that needs text between the brackets skips it.
  This one shows up because t2 expects two broken links, but other links of the same kind would be missed without a message.
- **Fix:** Add a row to 4.1: a dead link whose text is only inline code is still found.

## Per task

| Task | Sections sufficient? | Size right? | Dependencies right? |
|---|---|---|---|
| t1 | **No**: needs 2.4 (finding 1); findings 2 and 4 change its text | yes, medium | yes |
| t2 | yes | yes | yes; red if t1 links ahead (finding 2) |
| t3 | yes; the audit file is named | yes | yes; does not need t2 |
| t4 | yes | yes | yes |
| t5 | yes; fix findings 3 and 5 | yes, the largest medium one | yes |
| t6 | yes | yes | yes |
| t7 | yes | yes, small | yes |
| t8 | yes; finding 6 | yes | yes |
| t9 | yes | yes | yes |

Each task leaves the gate green on its own, apart from finding 2. The index checks name only sections that exist at that point (2.8, last
paragraph), and the status comparison skips documents without a status line.

## Claims verified as true

**Links**
- My own Python version finds 75 files, 345 links and exactly two broken ones, `global.md:1275` and `:1309`, both `../open_space.md`.
- The three example anchors in 4.1 come out as written. The living documents have no reference-style links and no HTML anchors.
- `DirAccess.get_directories()` skips dot-folders (run in Godot 4.6.3). The ignored folders are `.ai-kanban/`, `.godot/` and `graphify-out/`; all
  three are skipped. No untracked `.md` exists.

**Rosters**
- Folder counts: 28 enemies, 11 hazards, 2 structures, 1 ally, 6 racers. Scene counts: 7 race track pieces, 12 pickups, 1 interactable. Every folder
  is an element: shared scripts lie beside the folders, not in them.
- 5 main weapons, 2 sub-weapons and 15 modules without the empty id, all readable from a script at run time.
- The heading lists of 2.5 and 2.6 (9 + 10) match the 13 checked sections and 6 unchecked sections of 2.8. Nothing is missing or double.
- Both `## Variants` sections that the index links to exist.

**Points check**
- All 28 `<id>/<id>_config.tres` files exist, load, and write `score_value` out. Only `salvage_drone` is 0, so 27 enemies are compared.

**Template check**
- `HEADING`, `VERB_PREFIX`, `GAPS_PREFIX` and `ROWS` (17) exist in `test_enemy_docs.gd` with the meaning the plan gives them, and
  `load(…).HEADING` works.

**Moved and edited files**
- No test reads `scoring_guide.md`, a skill or `CLAUDE.md`. Tests only name the last two in comments. Only `docs/enemy-roster.md` is read, and it
  stays.
- The five places that name the old skill are all in 2.10. The loadout plan names it on line 64, inside its own `For every task`, and that epic still
  has open tasks and no dossier.
- `.claude/skills` is tracked, and the unattended agent has committed there before.

**Owner's choices**
- Final Resort: the menu promises "restore HP", but the code sets `mini(_saved_hp, current_health)`, so health never rises.
- The race mission's `scene_path` starts with `C:/Users/…`. `First Cup` and Edelia's Orbit both use `mission_number = 1`.
- All six racers have `permanent_charges = 10`; their documents say 1, or 2 for Bogomol.
- `score_tracker.gd` looks up the group `players`. `obstacle.tscn` is used by nothing, and `hacker_disruptor` only by tests.

**Records**
- `docs/epics-done/README.md` lists 12 of 22 dossiers, and the 10 missing ones each have a `REPORT.md`. The GUT patch count is three.

**Sources**
- The *Software Engineering at Google*, Diátaxis, Claude Code and Game Developer pages contain the quoted claims. The GDC talk page exists and is
  honestly marked as not watched. Tradeoffs are given for each choice.

**Not checked:** most single rows of the audit's section 5 (t3 re-checks each one), and the GUT time figure.
