# Combat content documents: every enemy, boss, hazard, structure, racer and enemy weapon on the standards, linking to the shared rules

## Summary for the owner

- **What changes for a reader.** Each of the 49 pages about an enemy, boss, hazard, structure, racer, track piece or enemy weapon opens with its status and two plain sentences, then *Design* (what the player meets), *Stats* (every number, with the setting it comes from) and *Implementation*. Shared rules (difficulty, routes, squads, the hub's groups, armour, warnings, hazards, the race) are told once on their rule page and linked, not retold in each ship's words.
- **What is new.** A page for the Ally Fighter, a page for the bombs and the energy torpedo, the finish line, the track obstacle and the track mine on the race track page, and four templates (racer, race track piece, ally, enemy weapon family).
- **What gets fixed.** The nine known wrong statements about these pages (racers Fang, Isac, Booster Gold and Bogomol, the Space Fortress's spin setting, the invented route action classes, a code comment about the race brake) and the new ones the research found (a fence warning of 0.9 s that is really 0.8 s, hub ships said to circle that really loop, the bosses' let-go rule, a bomb pool rule, and more).
- **What goes.** Plan pointers, "Build state" blocks and phase numbers in headings and text. The enemy roster keeps its overview and the spawning guide, and loses the parts that retell each enemy.
- **What stays the same.** No game behaviour, scene, value or art changes. Only two code comments change, both named by a recorded contradiction.
- **How the work runs.** The page conversions run strictly one after another, each waiting for the one before, because they share the index, the list of contradictions and the record of removed text. Slower, but no task can trip over another's half-done edits.
- **Left out on purpose.** Player weapons, ship modules, pickups, missions, the player characters and Infiltration (later phases); the hub map in the Open Space document keeps its positions; the undecided questions waiting for you (for example the racers' 10 shield charges) stay open and are marked on the pages.
- **Main risks.** Losing a fact while rewriting 600 KB of text (guarded by a record of every removed sentence and a fresh-reader lookup at the end); copying a wrong value into a Stats table (every value is checked against the scene or config, and a sample is checked again at the end); nobody plays the game, so the pages cannot be checked against what the player sees.
- **Choices with the default I took:**
  - Remove "(IDEAS §43)" and "(IDEAS §36)" from the two headings the enemy test requires, changing the test with them? *Default: yes.*
  - Does the hijack pulse (fired only by the Hacker Frigate) stay a section of the Hacker Frigate's page instead of getting its own? *Default: it stays.*
  - Do the Carrier and the Heavy Gunship, which have parts and phases like the bosses, use the boss template while staying under *Enemy ships* in the index? *Default: yes.*
  - May the header comment of Isac's prowl state be corrected, since the contradiction row names it? *Default: yes.*
  - The rocket page calls itself "the Missile Corvette's ordnance", but four other ships fire those rockets. Retitle it? *Default: yes.*
  - Does your decision of 2026-12-28 ("describe weapons as they work now; odd points wait for the weapon rework") cover the enemies' weapons too: rounds, rockets, bombs, mines, beams, the hijack pulse, turret mounts? *Default: yes, as this phase's scope and the contradiction list's own rule say it: such pages state today's behaviour with no "undecided" mark, and an odd point goes to the weapon-rework list. Questions you already have under "undecided" stay there.* (The first version of this plan limited it to the player's weapons; that was my reading, not yours.)

## For every task

**Goal.** Every element and enemy weapon family document under `assault/scenes/` stands on the shape of `docs/standards/documentation.md` §3, tells shared rules only by link, holds no history, and states only what the code does.
**No game behaviour changes.** No scene, resource value or art is edited. In code only two comments may change: the `cruise_factor` comment in `race_participant.gd` and the header comment of `isac_prowl_state.gd` (t22). Tests change only in t1, t2, t3 and t25; a conversion edits no test.
**Old text.** Line numbers mean commit `3d46c7df` (`git show 3d46c7df:<path>`). The epic folder is `docs/plans/cmy8mfnbl01czo32xx4s3sexz/`; `audit/enemies_a.md`, `audit/enemies_b.md`, `audit/others.md` and `audit/metrics.md` there hold, per document, the template mapping, the repeated rules, the history to remove, inbound links, facts living elsewhere and a truth check. Read your section before you write.

**One task at a time.** Every task depends on the one before it: t1 → t2 → t3 → t4 → t5 → t6 → t7 → t8 → t9 → t9b → t10 → t11 → … → t23 → t24 → t25 → t26. The conversions share `docs/game-reference.md`, `docs/discrepancies.md`, system pages and the earlier records, and `check_move.py` counts every sentence missing compared with `HEAD` as removed by the running change; so a task starts only when the one before it is committed. Edit a page of another task only on the single lines your section names.
**A run that cannot finish** keeps its record rows and its progress notes, and the next run continues from the working tree (the Carrier, 56 KB, and the Dreadnought, 53 KB, may need two runs). Never restart a page from the old text when a half-converted one is there.

**Shape of a document** (`documentation.md` §3; templates in `docs/standards/templates/`): `# Name — role`; `**Status:** <label>[ — note]` as the first non-empty line after the H1; two sentences (what it is; what the player has to do about it); `**Concepts:**` links; `**On this page:**` when longer than 100 lines; `## Design` (no class, file or node names, no numbers); for an `ENEMY.md` also `## Design checklist` (with `**Combat verb:** …?`, rows 1–17, `**Known gaps:**`) and `## Variants` where the gate lists variants; `## Stats` (`Property | Value | Setting`, the only place with numbers; difficulty values in a second table with one column per level); `## Implementation`; `## Proposals` only when there are any. `RACE_HAZARDS.md` instead has one `##` block per piece with `### Design`, `### Stats`, `### Implementation` inside.
**Templates.** Enemy, stationary enemy → `enemy.md`. Space Fortress, Dreadnought, Carrier, Heavy Gunship → `boss.md` (the last two stay under *Enemy ships* in the index). Hazard, structure → `structure_hazard.md`. Racer → `racer.md`; race track pieces → `race_track_piece.md`; ally → `ally.md`; enemy weapon family → `enemy_weapon_family.md` (these four are written by t3).
**Status labels**, exactly as the index row: `Implemented` for every enemy, boss, hazard, structure, family and the ally; `Implemented — the race cannot be opened from the hub` for racers and the track page; `Implemented — placed nowhere` for the Hacker Disruptor and the track obstacle (variant or piece level). The gate compares a row's label with the page's first `**Status:**` line, also for rows that link a heading (from t1 on).

**Borders: one home per fact.**
- Rule shared by several elements → `docs/game/systems/<id>.md`. The element page keeps one sentence in its own words and a link, plus its **own** values, actions, traps and tests.
- Link targets: `difficulty.md` (factors per level), `enemy_routes.md`, `squads.md`, `encounters.md` (leash, search, return home, respawn, hub budgets), `enemy_behaviour.md`, `health_and_armour.md`, `destructible_parts.md`, `boss_phases.md`, `wrecks_and_cover.md`, `jamming_and_emp.md`, `attack_warnings.md` (light colours: only there), `hazards.md`, `projectiles.md` (who can hit whom: only there), `race.md`, `scoring.md` (points: only there; remove score rows from Stats).
- Code of shared components stays in `docs/architecture/modules/` (`assault*.md`, `global*.md`, `open_space.md`). A fact about **one** element that stands there or on a system page is compared with the element page and given its home there; the module page keeps the code description and links. A value of one element on a system page moves to the element's Stats and the system page links it; a comparison table whose point is the comparison stays.
- The hub's map (positions of placed sites and patrols in `open_space.md`) stays; the element page links it.
- Enemy weapon with one firer (the hijack pulse) → a section of that firer's page. Families with several users → their family page beside the scenes (`BEAMS.md`, `MINES.md`, `ROUNDS.md`, `ROCKETS.md`, new `enemy_ordnance/BOMBS.md`).

**Truth.** The code wins. Check every Stats value in the scene, then the `.tres`, then the script default (`tools/codegraph/q explain <Class>` finds them). Never invent. Where the intention is open, the fact is stated and a line `> **Undecided:** <question>` follows it, matching a row under *Undecided* in `docs/discrepancies.md`; existing *Undecided* rows stay open and every page that states their fact carries the line. Remove a *document is wrong* row when you fix it; add a row for a contradiction you find and do not fix (in a page outside your task).
**Weapons** (owner, 2026-12-28, applied to **every** weapon, the enemies' included, as the phase scope and `docs/discrepancies.md` say): what a weapon does (a player weapon against an element; an enemy round, rocket, bomb, mine, beam, pulse or mount) is stated as it works today, with no *Undecided* line; an odd point becomes a row under *Waiting for the weapon rework*. Rows already under *Undecided* stay there, and their pages carry the line.
**History.** No `docs/plans/`, `docs/epics-done/`, `docs/ideas/` path, no *Build state*, no phase number, task key, `§` or `IDEAS` reference in headings or text, no "used to", "retired", "was renamed". Keep a reason that explains today's code.

**Nothing gets lost: three record checks, all run from the repository root.**
- This phase: `python3 docs/plans/cmy8mfnbl01czo32xx4s3sexz/check_move.py list <key>` prints every sentence gone from your pages or removed by your change; each needs a row in `docs/plans/cmy8mfnbl01czo32xx4s3sexz/migration/<key>.md` (`| Page | Line | Begins with | Fate | Home |`, fates `merged`/`duplicate`/`wrong`/`history`, home = `page → beginning of a heading`), and the record ends with `## Dropped`, `## Corrected`, `## Not confirmed`. Done when `check_move.py <key>` prints `moves: ok`. A sentence moved word for word needs no row: keep true sentences verbatim where you can.
- Earlier phases: when you rename or remove a heading, run `python3 docs/plans/cmy8mfnbl01czo32xx4s3sexz/rehome.py <page> "<old heading>" "<new page> → <new heading>"` so the *Home* cells of phase 2 and 3 records follow; then `python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py coverage` must print `coverage: ok` and `python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py all` must print `moves: ok`. If the phase 3 check lists an old sentence that your change reworded, add its row to the phase 3 record its output names (only *Home* cells and such added rows may change in older plan folders).
- `python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/pointers.py` must list no dead prose pointer (`page.md → *Heading*`).

**The gate check switches on page by page** (t1 writes it in `tests/integration/test_docs_integrity.gd`): every `.md` under `assault/scenes/` that has a `**Status:**` line must pass the whole shape check (status first and valid; `**Concepts:**`; `## Design`, `## Stats`, `## Implementation` in that order; no plan path or *Build state*; no history in headings; no `IDEAS §`, `epic §`, `plan §` or `Phase <n> t<n>` in the text). Writing the status line on your page switches the check on for it. There is no allow-list to edit; t25 makes the status line compulsory everywhere.
**Links.** Fix every inbound link and pointer to a heading you change, in the same task. The index rows of your elements (in `docs/game-reference.md`) are yours: link, status and sentence checked.
**Finish with** the three record checks, `test_docs_integrity.gd`, `test_enemy_docs.gd`, then `bash /agent/verify.sh`. Report each page's size before and after.

## 1. Scope and approach

### 1.1 What the research changed in the scope

The scope was re-validated against the code at `3d46c7df` (`2-research.md` → *Scope check*). Changes the plan adopts:

| # | Scope said | Plan |
|---|---|---|
| S2 | earlier record checks "stay ok" | 147 phase 2 rows and 517 phase 3 rows name a heading of these documents as their home, and 82 old sentences survive only word for word in `RACE_HAZARDS.md` (51, phase 3 task t22) and the roster (31, phase 3 t18 and t9). Every conversion re-homes those rows with a helper (`rehome.py`, t1) and adds rows to the phase 3 record for sentences it rewords. Phase 3 did the same to phase 2. |
| S3 | a record "in the way of phase 3" | a copy of phase 3's `check_move.py` with this phase's source commit and pages (t1) |
| S4 | finish line and track obstacle | also the **track mine**: its values stand only in Bogomol's page; they move to the track page (t21) |
| S6 | comments only where a row names them | the Isac row names the header comment of `isac_prowl_state.gd`; it is corrected (t22) |
| S8 | `ROCKETS.md`: links and borders only | its title and Concepts name only the Missile Corvette, though the Heavy Gunship, Carrier, Space Fortress and the Dreadnought's missile fan fire its rockets: the title is a wrong statement and is corrected; missing Stats rows (per-level turn rates of Cluster and Warhead, `lead_max`) are added (t11) |
| S11 | bosses on the boss template | the Carrier and the Heavy Gunship take it too (§11 of the writing rules already gives it to "a large ship with parts and a phase ladder"); their index section does not change |
| S12 | — | `boss.md` becomes a complete template that includes the gate's checklist and verb, tested like the enemy template (t3); otherwise a boss written to it fails the gate |

Nothing of this phase was done by an earlier phase. No earlier decision is contradicted. Phase 3 deferred "the roster's *First-pass roster* heading" to this phase (t2).

### 1.2 Requirements and where they are met

| Scope item | Tasks |
|---|---|
| 1. Convert 25 `ENEMY.md`, 10 `HAZARD.md`, 2 `STRUCTURE.md`, 6 `RACER.md`, `RACE_HAZARDS.md`, `BEAMS.md`, `MINES.md`; check `ROUNDS.md`, `ROCKETS.md`, `big_asteroid` links; keep the gate headings, rename only history | t2 (headings), t4–t23 |
| 2. Repeated shared rules → links, borders respected, element facts from module and system pages given their home | t4–t23 (§2.2) |
| 3. Build state, plan pointers and history in headings and anchors removed, links repaired | t4–t23; gate check t1 |
| 4. The nine discrepancy rows resolved, new contradictions added, Undecided rows marked | t7, t22, t24 and each conversion (§10) |
| 5. `ALLY.md`; finish line and track obstacle in `RACE_HAZARDS.md`; bombs and torpedo page; hijack pulse decided | t23, t21, t4, t15 |
| 6. Templates for racer, race track piece, ally, enemy weapon family; §11 updated | t3 |
| 7. Roster cut to overview and spawning guide; *First-pass roster* heading | t24, t2 |
| 8. Index rows, `docs/README.md`, rules, skills, `tests/README.md`; earlier checks ok; record; cheap gate checks | t1, t25, every task |
| Section 2: index rows of the nine sections; three *not documented yet* rows filled | each conversion; t25 final pass |
| Section 6: code is truth, undecided marked, contradictions rowed | every task; t26 truth check |
| Closing truth check and fresh-reader lookup | t26 |

Other parts of the original idea (player weapons, upgrades, pickups, missions, player characters) belong to later phases.

### 1.3 Decisions and alternatives rejected

- **Shared rules: one sentence + link, element values kept** (research A2). Rejected: deleting the section and leaving one Concepts link (A1: a reader of one ship no longer learns what *this* ship does; phase 3's lookup found facts only when the element page linked their page); moving everything to system pages (A3: breaks the border).
- **Infrastructure first, gate checks with shrinking allow-lists** (B1). Rejected: checks at the end (B2): each task would invent its own record method, and nobody would prove a page passes when it is converted.
- **Rename both history headings in one early task** (C1). Rejected: keeping them (C2: the only history left in every enemy page, against §9 of the writing rules).
- **Bombs page `enemy_ordnance/BOMBS.md`**: in the code the torpedo is a pursuit bomb (`Kind.PURSUIT_BOMB` in `energy_torpedo.tscn`), so "bombs" names all three; `ORDNANCE.md` would read as the whole folder including `mines/`.
- **Hijack pulse stays in `hacker_frigate/ENEMY.md`** (heading `### The Hijack Pulse` under *Design*): one firer; the player-side rule is on `jamming_and_emp.md`; a family page would restate it. The writing rules gain the sentence "an enemy weapon with one firer is a section of its firer's document" (t3).
- **Turret mounts stay on `defense_turret/ENEMY.md`**: the mount scenes live in its folder and the heavy ships and `assault.md` already point there; no family page for mounts in this phase.
- **Earlier records re-homed** (E1). Rejected: keeping old headings word for word (E2: defeats the conversion), freezing the earlier checks (E3: the scope says they stay ok).
- **Groups of conversions by theme and size.** A task holds at most about 45 KB of old text; the Fighter (33 KB) is alone and the Gatling Interceptor goes with the rounds page (t9b). The Carrier (56 KB) and the Dreadnought (53 KB) are one page each and cannot be split without leaving a half-shaped page between two commits; they run under phase 3's rule: a run that cannot finish keeps its record and notes, and the next run continues. A task's pages share links and rules, so one agent reads each system page once.
- **Tasks run one at a time** (a `dependsOn` chain t1 → … → t26). The conversions share the index, `docs/discrepancies.md`, system pages and the earlier records, and the record check counts what is missing compared with `HEAD` as removed by the running change. Phase 3 ran the same way. Rejected: making every shared edit concurrency-safe (each task would still need a private view of `HEAD`, which a shared working tree does not give).
- **No allow-list in the gate.** The shape check applies to every page that carries a `**Status:**` line; a conversion switches it on by writing that line, and t25 makes the line compulsory. Rejected: a shrinking `UNCONVERTED` list edited by every conversion (one shared array, and a test that fails one task for another's page). Today only the three pages that already pass (`big_asteroid/HAZARD.md`, `ROUNDS.md`, `ROCKETS.md`) have a status line.
- **The owner's weapons decision covers enemy weapons too.** The phase scope states it without a limit, and `docs/discrepancies.md` says "a row about a weapon goes under *Waiting for the weapon rework*". The first plan limited it to player weapons; that reading is withdrawn and is listed as an owner choice.
- **One owner for the bosses' let-go rule.** t6 checks all four ships that `encounters.md` → *Ships that keep their own rules* names and corrects that paragraph itself; no other task touches it.

## 2. Converting a document: the steps

This section is for every conversion task (t4–t23). Your own section in §6 names your pages, your index rows, your discrepancy rows and your special cases.

### 2.1 The steps

1. **Read.** Your section of the audit (`docs/plans/cmy8mfnbl01czo32xx4s3sexz/audit/…`), the page as it is now (an earlier task may have changed it; its changes stay), the template, and the system pages your page links.
2. **Check the truth.** Every Stats value: scene (`.tscn`) first, then `.tres`, then the script's `@export` default; constants in the script. Every rule: in the brain or component code. The audit's truth check is a start, not a proof: re-read anything you write. Values that differ from the old page are corrections; list them under `## Corrected` in your record.
3. **Write the page in place** (same path, same file name), on the template:
   - Title `# <Name> — <role>`, the status label of the index row, two sentences, `**Concepts:**`, `**On this page:**` if over 100 lines.
   - *Design* in words: behaviour (trigger, action, end), telegraphs (what the player sees; colours by link to `attack_warnings.md`), counterplay, what differs between Assault and Open Space, difficulty in words. No numbers, no class/file/node names.
   - For an `ENEMY.md`: `## Design checklist` with `**Combat verb:**` (keep the verb word for word: the roster's *Roster at a glance* must match it), rows 1–17 (evidence may name tests and settings), `**Known gaps:**`; `## Variants` with `` `<dir>` `` and `Its question is "…?"` where the gate lists a variant.
   - *Stats*: `Property | Value | Setting`; Setting is the export or resource field (`hull.max_health`, `bomber_config.tres` → `run_period`, `fang_hunt_state.gd` → `fire_cd`). Per-level values in a second table `Property | Easy | Normal | Hard | Very Hard | Setting`. Add `threat_cost` where the config sets it, and the hazard and wreck profile fields. No points (link `scoring.md` → *Base points* in Concepts).
   - *Implementation*: scene and nodes, brain and its phases, weapons and pools, route actions (the action names the file `<family>_route_actions.gd` accepts; that file declares no class), encounter use (what it posts and answers; link the hub map), spawning (builder call), tests (every test file it names must exist), files. Code sentences that are still true are kept **word for word**: that needs no record row.
4. **Replace repeated shared rules by links** (§2.2).
5. **Bring home facts about this element** that stand elsewhere: the audit's *Facts living elsewhere* table names them. Compare first; add what is missing to your page; remove the element's value from a system page and leave a link; leave code descriptions in module pages; leave the roster alone (t24 cuts it).
6. **Remove history** (`For every task` → *History*). A heading that names a class or a plan section gets a plain name.
7. **Repair links.** Inbound anchored links and prose pointers named in your section, and any `grep -rn "<FILE>.md#"` finds; the index rows of your elements; `docs/discrepancies.md`.
8. **Records and checks** (§2.3). Your pages now carry a `**Status:**` line, so `test_every_element_document_is_on_the_shape` in `tests/integration/test_docs_integrity.gd` checks them: run it and fix every message it prints for your pages. Do not edit the test. Then run the gate.

### 2.2 What stays, what becomes a link

| Text in an element page | Becomes |
|---|---|
| *Encounter lifecycle* paragraph (byte-identical in 11 enemy pages) | deleted; one Concepts link to `encounters.md` covers it (fate `duplicate`) |
| *Assault: route actions* two-paragraph block (12 pages) and invented `<Family>RouteActions` class names | deleted; Implementation › *Route actions* lists this ship's actions and their values, names the file, links `enemy_routes.md` |
| "Route … stays Normal" opening of *Difficulty* (10 pages) and every difficulty factor | one Design sentence + link to `difficulty.md`; the element's per-level values go in its second Stats table |
| *Squad reactions*, *Idle profile*, hangar-child ESCORT paragraph | one Design sentence + link to `squads.md`; the table of messages this ship posts and answers stays in Implementation › *Encounter use* |
| *Hub idle* | the ship's idle profile, radius and speed stay (Stats + Encounter use); the shared rule links `enemy_behaviour.md` / `encounters.md` |
| armour, shields, plates, repair | rule → `health_and_armour.md`; this ship's values stay in Stats |
| parts, phase ladders, reinforcements, ram, wake | rule → `destructible_parts.md`, `boss_phases.md`; the ship's parts, rungs and values stay |
| cover, wrecks left by a death | rule → `wrecks_and_cover.md`; the ship's profile values stay |
| jamming, EMP, hijacked rockets | rule → `jamming_and_emp.md`; the ship's own answer (what EMP does to it) stays |
| light colours, warning signs | colour meaning → `attack_warnings.md`; this attack's telegraph and duration stay |
| who can hit whom, shoot-down, friendly fire | → `projectiles.md` only |
| hazards, pulls, avoidance | rule → `hazards.md`; the hazard's own values stay in its page |
| racers: top speed, pads, brake, lethal contact, shield charges | rule → `race.md`; the racer's values and states stay |
| known gap "the attack can start off-screen" (7 pages) | one `**Known gaps:**` line per page, without the phase reference |
| test traps of this element | *Implementation › Tests* of the page; traps that cover many things → `tests/README.md` |
| hub positions and patrol names | stay in `open_space.md`; one link from *Encounter use* |

A comparison table on a system page stays when comparing is its point (for example the bubble table in `health_and_armour.md`); the element page states its own value and links the table. These system-page values belong to one element and move to it, leaving a link: `attack_warnings.md` Stats (Hacker 1.6 s, Swarm 0.12 s), `health_and_armour.md` Stats (Ram plates; Support Ship repair, shield and regen 3.0 / 1.5 / 4.0), `jamming_and_emp.md` Stats (the Hacker lock per level).

### 2.3 The record and the checks

**This phase's record.** `check_move.py` (written by t1, a copy of phase 3's) compares the old text at commit `3d46c7df` with all living documents. Pages it reads: the 49 `.md` files under `assault/scenes/`, `docs/enemy-roster.md`, the 17 pages of `docs/game/systems/`, the module pages `assault.md`, `assault_levels.md`, `assault_routes.md`, `global.md`, `global_combat.md`, `global_enemy_ai.md`, `global_hazards.md`, `open_space.md`, and `docs/game-reference.md`. Page keys in records: the folder name for an element page (`carrier`, `emp_zone`, `fang`, `laser_fence`), the file stem for others (`RACE_HAZARDS`, `BEAMS`, `MINES`, `ROUNDS`, `ROCKETS`, `roster`, `reference`, `difficulty`, `assault`, `global_combat`).

| Command | What it does |
|---|---|
| `check_move.py list t6` | every sentence and table row of t6's pages that is in no living document, and every one this change removed from any read page, with page, old line and owner |
| `check_move.py t6` | `moves: ok` when each has a row in some record, `migration/t6.md` exists with its three lists, and every home named in any record exists |
| `check_move.py all` | closing: every page, every task with an area has a record |

The check counts a sentence as "removed by this change" by comparing the working tree with `HEAD`. That is right only because the tasks run one at a time and the one before yours is committed: never start while another task's edits are uncommitted in the tree.

Rules (as in phase 3):
- The row goes into the record of the task that made the change, also when the text belongs to another task's page.
- *Begins with* quotes the first words as `list` prints them (8 characters or more; `|` inside written `\|`). A row stands for the gone sentences after it in the same paragraph, list item or table, at most 1,000 characters. A new paragraph needs a new row. A table row counts as one sentence, so a changed value is a gone row.
- Fates: `merged` (told there in other words), `duplicate` (that place already told it), `wrong` (that place says what is true), `history` (last cell says why nobody needs it). The first three need `page → heading` (at least the first 5 characters of an existing heading or bold opening); several homes separated by `;`. A value, trap or instruction that is still true is never `history`.
- Read what `list` prints under *To read*: numbers of an old sentence that its home lacks are lost values unless they were line numbers or wrong.
- The record ends with `## Dropped`, `## Corrected`, `## Not confirmed` (a few lines each, or `nothing`); the closing report is written from them.

**Earlier records.** Phase 2 (`docs/plans/cmy6kycm3006vo32xi7nityas/migration/`) and phase 3 (`docs/plans/cmy7e55mf00izo32xr8unk4rf/migration/`) name homes as `page → heading`; matching is by prefix, so dropping a trailing history tag breaks nothing, but a renamed or removed heading does. `rehome.py <page> "<old heading>" "<home>"` rewrites those *Home* cells (`--dry-run` shows them first). Then `check_migration.py coverage` → `coverage: ok` and phase 3 `check_move.py all` → `moves: ok`. When phase 3's check lists an old sentence that survived only word for word in your page (the 51 in `RACE_HAZARDS.md`, the 31 in the roster), add a row for it to the phase 3 record that its output names (`t22.md`, `t18.md` or `t9.md`), in phase 3's format. Change nothing else in older plan folders.

**Pointers.** `python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/pointers.py` lists prose pointers (`page.md → *Place*`) that lead nowhere; it must list none that your change created.

### 2.4 Boss pages: what the four share (t5, t6, t7, t8)

The Carrier (t5), the Dreadnought (t6), the Space Fortress (t7) and the Heavy Gunship (t8) are written on `docs/standards/templates/boss.md`, which t3 made complete: the enemy template's sections in order, with the boss parts inside them (Design › Parts, Phase ladder, Escorts, Death; `## Design checklist` with `**Combat verb:**`, rows 1–17 and `**Known gaps:**`; Stats › Parts; Implementation › Part nodes, Phase driver, Reinforcement bays, Placement) and `**On this page:**`. The page passes `test_enemy_docs.gd` like every `ENEMY.md`.

| Old text | Goes to |
|---|---|
| parts (modules, `EnemyModule` children, `ModularHull`) | Design › Parts in words; Stats › Parts (part, health from `EnemyModule.max_health` in the ship's `.tscn`, what breaking it does); Implementation › Part nodes. The shared rule (how parts take damage, what a broken part leaves) is one sentence + link to `docs/game/systems/destructible_parts.md` |
| phase ladder, rungs | Design › Phase ladder: what changes at each rung, in words; thresholds and timings in Stats with their settings; Implementation › Phase driver. Shared rule → `docs/game/systems/boss_phases.md` |
| hangars, escorts, reinforcements | Design › Escorts; their counts and timings in Stats; Implementation › Reinforcement bays. How escorts behave as a group → `docs/game/systems/squads.md` |
| ram, engine wake, death, wrecks | Design › Death (and the attack it belongs to); values in Stats; rules → `destructible_parts.md`, `docs/game/systems/hazards.md`, `docs/game/systems/wrecks_and_cover.md` |
| bold blocks on bullet density and difficulty | facts pinned by tests → Implementation › Tests; per-level values → the second Stats table (`Property \| Easy \| Normal \| Hard \| Very Hard \| Setting`); the rule → link `docs/game/systems/difficulty.md` |
| *Art* | Implementation › Scene |
| route action table | Implementation › Route actions: the action names `<family>_route_actions.gd` accepts (that file declares no class), each with its values; a "described duration" column becomes Stats rows or goes; rule → `docs/game/systems/enemy_routes.md` |
| *Squad reactions*, *escorts can be baited*, *Idle escort*, *Assault: route actions* tails | the messages this ship posts and answers → Implementation › Encounter use; what the player can exploit → Design › Counterplay; the shared rule → link `squads.md` / `docs/game/systems/encounters.md` |

- **The parts link from the shared page.** `docs/game/systems/destructible_parts.md` lines 148–151 hold one link per heavy ship (Carrier, Dreadnought, Space Fortress, Heavy Gunship) to `#parts-modules-enemymodules-modularhull-beside-them`. Repoint your ship's line, and only it, to the new heading. The template yields two `### Parts` headings: the one under *Design* has the anchor `#parts`, the one under *Stats* `#parts-1`. Link `#parts` unless the line is about values. Check the anchor with `test_docs_integrity.gd` (it resolves every anchor).
- **The let-go rule is t6's alone.** `encounters.md` → *Ships that keep their own rules* says the Carrier, the Space Fortress, the Dreadnought and the Twin-Laser Drones "have no leash … the moment you pass the let-go range they go home". t6 checks it against all four brains and corrects the paragraph itself. t5, t7 and t8 do not edit that paragraph and add no discrepancy row about it; their pages link `encounters.md` for the rule and state their own `lose_radius` (and the Dreadnought its `lose_seconds`) in Stats.
- **Player weapons against the boss** (the Sniper Shot, rockets on parts) are stated as they work today, with no *Undecided* line; an odd point becomes a row under *Waiting for the weapon rework* in `docs/discrepancies.md`.
- **Earlier records.** Many phase 2 and 3 rows name a heading of these pages as their home: run `rehome.py` for every heading you rename or remove, then the phase 2 and phase 3 checks.
- **Size.** These are the largest pages (35–56 KB). A run that cannot finish keeps its record and notes; the next run continues from the working tree.

## 3. The gate checks and the record tools (t1)

### 3.1 The gate checks

All in `tests/integration/test_docs_integrity.gd`, file reads and regular expressions only (GUT time is about 223.5 of 240 s; these add well under a second). Reuse the file's `_tables()`, `_one_link`, `_slugs()`, `STATUSES` and `_row_messages()`; no second Markdown reader. **No allow-list:** nothing in this file is edited by the conversion tasks (t4–t23); only t25 changes it again.

1. **Element documents on the shape.** A function `_element_doc_messages(path: String, text: String) -> Array[String]` returns one message per fault, each naming the path:
   - no `**Status:** <label>` as the first non-empty line after the H1, or a label (the part before ` — `) not in `STATUSES`;
   - no `**Concepts:**` line before the first `## ` heading;
   - `## Design`, `## Stats` and `## Implementation` missing or not in that order (other `##` headings may stand between them, for example `## Design checklist`, `## Variants`). **Exception:** a path ending in `race/track/RACE_HAZARDS.md` is checked per piece instead: every `## ` block except `## The hazard contract`, `## Tests` and `## Files` must hold `### Design`, `### Stats`, `### Implementation` in that order before the next `## `;
   - any `docs/plans/`, `docs/epics-done/`, `docs/ideas/` or `Build state` anywhere in the text;
   - a heading with history: `§`, `IDEAS`, `Phase <digit>`, a task key in parentheses or after a comma (`(t7`, `, t12`), `R<digit>.<digit>`. It must not flag `Phase ladder`, `Two phase tracks`, `Attack B`, `Design checklist`;
   - history in the text, by patterns that real prose does not hit: `IDEAS §`, `epic §`, `plan §`, `Phase <digits> t<digits>` (regular expression `Phase \d+ t\d+`).
   **Which files.** The test `test_every_element_document_is_on_the_shape` sweeps every `*.md` under `res://assault/scenes/` (recursive; at least 49 files) and applies the function to each file that has a `**Status:**` line anywhere. A file without one is skipped, so the check switches on page by page as each conversion writes its status line. Today exactly `big_asteroid/HAZARD.md`, `projectiles/enemy_bullet/ROUNDS.md` and `projectiles/enemy_rockets/ROCKETS.md` have one, and they must pass from t1 on (run it; if one does not, fix that page's shape in t1 without changing a fact, and say so). t25 adds the test that every swept file has a status line.
2. **Status of rows that link a heading.** `_row_messages()` today compares a row's status label with the first `**Status:**` line of its page only when the link has no `#`. Compare also when it has one (the page part decides). Pages without a status line are still skipped, so this switches on page by page as conversions add status lines.
3. **Every row of the nine combat sections links a page** (function and synthetic cases now; the real index is asserted by t25). A function `_combat_row_messages(text: String) -> Array[String]`: in the sections `Enemy ships`, `Stationary enemies`, `Bosses`, `Hazards`, `Structures`, `Enemy weapons`, `Allies`, `Racers`, `Race track pieces` of `docs/game-reference.md`, a row that says `not documented yet` or links into `docs/architecture/` gives a message. t1 tests it on synthetic text only, because four real rows (Ally Fighter, Finish line, Track obstacle, Bombs and torpedo) fail it until t4, t21 and t23 have run; t25 adds the real-index test.

The test header comment, `tests/README.md` → *The documentation check: a broken link or a missing index row fails* and the *Check links* table of `.claude/skills/game-documentation/SKILL.md` name the new messages and say that the shape check applies to a page once it has a status line.

### 3.2 The record script and the re-home helper

- `docs/plans/cmy8mfnbl01czo32xx4s3sexz/check_move.py`: copy of `docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py` with `SOURCE = "3d46c7df"` (first confirm with `git diff --stat 3d46c7df HEAD -- assault/scenes docs/game docs/enemy-roster.md docs/architecture/modules docs/game-reference.md` that nothing in those pages changed since; otherwise use the newest commit before t1 and update this plan's `For every task`), `PAGES` = the pages and keys of §2.3 (element pages found by globbing `assault/scenes/**/*.md` at `SOURCE`), and `AREAS` = each task's own pages:

| Key | Pages (keys) |
|---|---|
| t4 | `bomber` |
| t5 | `carrier` |
| t6 | `dreadnought` |
| t7 | `space_fortress` |
| t8 | `heavy_gunship` |
| t9 | `fighter` |
| t9b | `gatling_interceptor`, `ROUNDS` |
| t10 | `swarm_drone`, `razor_drone` |
| t11 | `missile_corvette`, `ROCKETS` |
| t12 | `ram_corvette`, `support_ship` |
| t13 | `sniper`, `bonus_drone`, `salvage_drone` |
| t14 | `mine_layer`, `MINES`, `minefield` |
| t15 | `hacker_frigate`, `jamming_structure`, `emp_zone` |
| t16 | `twin_laser_drone`, `laser_tender` |
| t17 | `BEAMS`, `laser_emitter`, `laser_fence`, `laser_ray` |
| t18 | `defense_turret`, `turret_group` |
| t19 | `heavy_emplacement`, `power_source`, `shield_generator` |
| t20 | `small_asteroid`, `big_asteroid`, `energy_anomaly`, `engine_wake`, `gravity_field`, `gravity_well`, `reactor_field`, `wreck` |
| t21 | `RACE_HAZARDS` |
| t22 | `pacer`, `reacher`, `fang`, `isac`, `booster_gold`, `bogomol` |
| t23 | (none: new page; rows only for what it removes elsewhere) |
| t24 | `roster` |
| t25 | `reference` |

  System and module pages belong to no area: a task that removes a sentence there is told by `list` and writes the row. Keep `NOT_LIVING`, the fates, the lists and `MAX_ROW` as in phase 3. `all` requires a record for every key in `AREAS` (t23's may hold only its three lists) and accepts a record of a task without pages (t2) when it holds rows for text that task removed elsewhere.
- `docs/plans/cmy8mfnbl01czo32xx4s3sexz/rehome.py <page path> "<old heading>" "<new home>" [--dry-run]`: in every `migration/*.md` of the phase 2 and phase 3 folders, rewrites only the *Home* cell parts whose page matches and whose heading begins with `<old heading>`'s first words; prints each change; touches no other cell.
- `docs/plans/cmy8mfnbl01czo32xx4s3sexz/migration/` exists (t1 writes no record of its own).
- Try both in a scratch copy: a reworded sentence of `bomber/ENEMY.md` is listed; a heading renamed in `emp_zone/HAZARD.md` breaks phase 3 coverage until `rehome.py` runs; the untouched project gives `moves: ok` for `list` with no rows.

### 3.3 Tests

| Test | Cases |
|---|---|
| `test_every_element_document_is_on_the_shape` | the real tree: the sweep finds at least 49 files; every file with a status line passes (at t1: the three named in §3.1) |
| `test_an_element_document_off_the_shape_fails` | synthetic pages, each giving its own message: no status line (but `**Status:**` later in the text); a bad label; no `**Concepts:**`; `## Stats` before `## Design`; no `## Implementation`; a `docs/plans/` path; `Build state`; headings `## Squad (t9, epic §2.5)`, `## Encounter lifecycle (Phase 13)`, `### Assault (R8.18)`, `## Design checklist (IDEAS §43)`; body lines `see IDEAS §36`, `as the epic §2.5 says`, `plan §6.1`, `added in Phase 15 t10`; a `RACE_HAZARDS.md` path whose `## Finish line` block has no `### Stats` |
| `test_element_documents_that_must_not_fail` | a page on the shape with `## Design checklist` and `## Variants` between Design and Stats; headings `## Phase ladder`, `### Two phase tracks`, `### Attack B`; body text `the phase ladder`, `phase 2 of the fight`; a status with a note; a `RACE_HAZARDS.md` path with two complete piece blocks plus `## The hazard contract`, `## Tests`, `## Files` |
| `test_a_page_without_a_status_line_is_not_checked_yet` | a synthetic page with old headings and a plan path but no status line gives no message from the sweep's filter (proves the switch) |
| `test_a_row_with_a_heading_link_compares_its_status` | synthetic row `Implemented` linking `x.md#y` to a page with `**Status:** Proposed` fails; same with `Implemented — placed nowhere` against `Implemented` passes |
| `test_a_combat_row_without_a_page_fails` | synthetic index: a `not documented yet` row under *Hazards* fails; a row under *Main weapons* with `not documented yet` passes; a row under *Enemy weapons* into `architecture/modules/assault.md#x` fails; a row under *Racers* linking `assault/scenes/race/racers/x/RACER.md` passes |

Each new test is read once in the GUT output (a script that does not compile is skipped, not failed).

## 4. Headings without history (t2)

Rename, in one change, with the test. At `3d46c7df` the living files that hold `IDEAS §43`, `IDEAS §36` or `§36 entry` (outside `docs/plans/`, `docs/epics-done/`, `docs/ideas/`) are exactly: the 25 `ENEMY.md` under `assault/scenes/enemies/`, `docs/enemy-roster.md`, `docs/standards/templates/enemy.md` and `tests/integration/test_enemy_docs.gd` (lines 4, 16, 24 and 350). `tests/README.md` and `.claude/skills/game-documentation/SKILL.md` hold neither tag; no link uses an anchor with it. Re-run `grep -rn "IDEAS §43\|IDEAS §36\|§36 entry" --include=*.md --include=*.gd --include=*.py .` outside those three folders before and after.
- `## Design checklist (IDEAS §43)` → `## Design checklist`: `HEADING` (line 16) and the header comment (line 4, "17-row design checklist (IDEAS §43)" → "17-row design checklist") in `tests/integration/test_enemy_docs.gd`; the heading line in all 25 `ENEMY.md`; `docs/standards/templates/enemy.md`. The template test in `test_docs_integrity.gd` reads the constant, so it follows.
- `## First-pass roster (IDEAS §36)` → `## First-pass roster`: `FIRST_PASS_HEADING` (line 24); the synthetic table header `| §36 entry | Scene |` in `test_a_first_pass_row_for_no_scene_fails` (line 350) → `| Entry | Scene |`; `docs/enemy-roster.md`: heading (line 62), the column header `| §36 entry | …` (line 66) → `| Entry | …`, and its sentence "The idea's recommended first pass, …" rewritten to say what the table is today without history (for example: "Thirteen ships the roster was first built around: eleven combat types and two bosses. All thirteen are built and placed."). Check that the test's table reader does not depend on the old column header.
- Phase 2/3 record homes that name `Design checklist (IDEAS §43)` still match by prefix; run `check_migration.py coverage` and phase 3 `check_move.py all` to prove it. Headings are not sentences, so this phase's `check_move.py` needs no record for the rename; if the roster's rewritten sentence is listed by this phase's `check_move.py list t2`, write its row in `migration/t2.md`; if phase 3's `check_move.py all` lists it, add the row to the phase 3 record its output names.
- `test_enemy_docs.gd` (9 tests) and `test_docs_integrity.gd` pass. Add no status line to any page (the element pages are converted later; the shape check stays off for them).

## 5. Templates and writing rules (t3)

Four new templates in `docs/standards/templates/`, each in the style of the existing ones (a short intro with the home and good examples, then one fenced Markdown skeleton with placeholders), and §11 of `docs/standards/documentation.md` updated (the sentence "Racers, race track pieces, … have no template yet" keeps only missions, interactables and player characters).

- **`racer.md`** (home `RACER.md` beside the racer scene). `# <Name> — <role>`, status `Implemented — the race cannot be opened from the hub`, two sentences, Concepts (`race.md` always). `## Design`: `### Behaviour` (each state in words: when it enters, what it does, when it leaves), `### Attacks` (weapon, target choice, range), `### Telegraphs`, `### Counterplay`. `## Stats`: ship values (Health, Top speed, Speed decay, Shield charges with the `> **Undecided:**` line while the 10-charge row is open) with settings in the scene or `race_participant.gd`; one table per state or one with a *State* column, settings as `<state script>` → `<export>`. `## Implementation`: `### Scene`, `### States` (the state graph as a text diagram, transitions, the shared dodge reflex by link), `### Tests`, `### Files`. Good example: written by t22 (name Pacer until then).
- **`race_track_piece.md`** (one shared page, `RACE_HAZARDS.md`). Page header: `# Race track pieces — …`, status, two sentences, Concepts (`race.md`), `**On this page:**`. `## The hazard contract`: the shared rule in one sentence + link to `race.md`, the code contract for authors. Then one `## <Piece name>` per piece, each with an optional `**Status:**` line when the piece's note differs (the track obstacle), two sentences, `### Design` (role, who it affects, contact rule, telegraph, how it ends, how it breaks), `### Stats` (`Property | Value | Setting`), `### Implementation` (script, scene, group, where placed). Then `## Tests` and `## Files`. Say in the intro that index rows link the piece's `##` heading.
- **`ally.md`** (home `ALLY.md` beside the ally scene). `## Design`: `### Behaviour`, `### Weapon`, `### Who it can hit and what hits it` (by link to `projectiles.md`), `### How it ends`. `## Stats`. `## Implementation`: `### Scene`, `### Route use`, `### Weapon`, `### Spawning`, `### Tests`, `### Files`.
- **`enemy_weapon_family.md`** (home: the family's folder under `assault/scenes/projectiles/`), taken from the accepted shape of `ROUNDS.md` and `ROCKETS.md`. `## Design`: `### Rules of play` (what every kind shares, rules by link), `### <Kind>` per kind, `### Who fires them` (table `Launcher | Kinds | Link`). `## Stats`: one row per kind (or one table per kind) with settings; values a launcher overrides are marked "set by <launcher>" and the launcher's page holds them. `## Implementation`: `### Owner scripts`, `### The contract with a launcher`, `### Traps`, `### Tests`, `### Files`. Good examples: `ROUNDS.md`, `ROCKETS.md`.

Also:
- **`boss.md`** becomes a complete skeleton: the enemy template's sections in order with the boss parts placed inside them (Design › Parts, Phase ladder, Escorts, Death; `## Design checklist` with `**Combat verb:**`, rows 1–17 and `**Known gaps:**`; Stats › Parts; Implementation › Part nodes, Phase driver, Reinforcement bays, Placement), and an `**On this page:**` placeholder. Its intro says it is used by the two bosses and by the Carrier and the Heavy Gunship.
- A test `test_the_boss_template_satisfies_the_enemy_gate` in `test_docs_integrity.gd`, like the enemy one (`ENEMY_TEMPLATE` gets a sibling `BOSS_TEMPLATE`).
- `enemy.md`: under *Route actions*, *Encounter use* and *Difficulty* a one-line guide "this element's own …; the shared rule is a link to <page>"; under *Stats* "no points: they are on `scoring.md`".
- `documentation.md` §2: the *Ally* row loses "(later)" only when t23 has written the page (t3 leaves it); the *Enemy weapon family* row gains the sentence "An enemy weapon with exactly one firer is a section of the firer's document (the hijack pulse in the Hacker Frigate's)" and names `BOMBS.md` in backticks (t4 makes it a link). §11 rows for the four templates.
- `.claude/skills/game-documentation/SKILL.md`: the list of templates.

No element page is converted here; the good-example links of the new templates may name pages that t9–t22 convert (they are links to existing files, so they work).

## 6. The conversions

Each subsection is one task. Follow `## 2. Converting a document` (steps 2.1, borders 2.2, records 2.3; the four boss pages also 2.4). Audit sections hold the detail for each page.

### 6.1 Bomber and the bombs page (t4)

Pages: `assault/scenes/enemies/bomber/ENEMY.md` (169 lines, 18.6 KB; enemy template) and a new `assault/scenes/projectiles/enemy_ordnance/BOMBS.md` (enemy weapon family template, `docs/standards/templates/enemy_weapon_family.md`). Audit: `audit/enemies_a.md` → `## bomber` and `## Ordnance family page (bombs, gravity bombs, torpedo)` (values, users, sources, outline). Where the audit or `2-research.md` says the Bomber uses "all three" bombs, read it as the Bomber's three pools: gravity bomb, pursuit bomb, mine.

- **Who fires what (from the code).** The Bomber's pools are `GravityBombPool`, `PursuitBombPool` and `MinePool` (`bomber.gd`, `difficulty_pool_sizes()`): it drops the **gravity bomb** and the **pursuit bomb** and lays **mines** (mines stay on `MINES.md`). It never fires the torpedo. The **energy torpedo** (`energy_torpedo.tscn`, `Kind.PURSUIT_BOMB`) is fired only by the Dreadnought's torpedo tube (`defense_turret/mounts/torpedo_tube_mount.gd`, variant `TORPEDO_TUBE` = 10, authored only in `dreadnought.tscn`). No other element uses these scenes.
- **The warning blink is not shared.** `warning_time` is 1.0 in `gravity_bomb.tscn`, 0.5 in `energy_torpedo.tscn` and 0.0 in `pursuit_bomb.tscn`: only the gravity bomb and the torpedo blink before they blow. Say so per kind; check every other "shared" property in the three scenes and `enemy_ordnance.gd` before calling it shared.
- `BOMBS.md`: `# Bombs — gravity bomb, pursuit bomb and energy torpedo`, `**Status:** Implemented`, two sentences, `**Concepts:**`. Design › *Rules of play*: only what the three really share (for example shot down, set off by proximity, a blast, outliving the dropper, never scored; each verified, each by link where a system page owns it: `projectiles.md`, `attack_warnings.md`, `scoring.md`); bending in pulls and flying straight in a lit jammer by link to `hazards.md` / `jamming_and_emp.md`. One `### <Kind>` per kind. *Who fires them*: `| Launcher | Kinds | Link |` with the Bomber (gravity bomb, pursuit bomb) and the Dreadnought (energy torpedo, through its torpedo tube). Stats: one table per kind from the three `.tscn` files and `enemy_ordnance.gd`; the Bomber's drop overrides (`bomber_config.gd`) are named "set by the Bomber at the drop" and stay in the Bomber's Stats; the tube's `launch_speed` 160 and `charge_seconds` 1.0 stay for the Dreadnought's Stats (t6; link). Implementation: scenes and layers, the `EnemyOrdnance` contract (`expired`, `reset()`, `launch()`, the proximity poll, the blast, the gravity field left behind), `EnemyOrdnanceScenes`, pools (the Bomber's two bomb pools; the Dreadnought's torpedo pool), tests (`tests/integration/test_enemy_ordnance.gd`, `test_turret_mount_variants.gd`, `test_enemy_bullet_lifetime.gd`: check which exist), files. `mine.tscn` and the mines: one link to `mines/MINES.md`, no mine values.
- **Move, not copy**, the bomb and torpedo facts from `bomber/ENEMY.md` (lines 64–67, 85, 146), `dreadnought/ENEMY.md` (188, 201–223, 239–242, 304, 400, 430–431: only the facts about the torpedo itself; the tube, its timing with the fan and the charge stay for t6), `assault.md` 214–223 (leave one line of code description and a link) and 287–288. These Dreadnought lines are the only lines of that page t4 edits; t6 converts the rest.
- Fix in the pages you change: candidate 5 (`hazards.md` says only guided rockets and gravity bombs bend; pursuit bombs and the torpedo bend too, `hazard_pull_scale()` is 1.0 for every non-mine kind; row in `migration/t4.md`, fate `wrong`); candidate 6 (the gravity bomb does not just fly straight and end at 16 s / 1800 px: it bends in pulls, blasts at its aim distance + `max_travel_margin` 120 and leaves a gravity field); candidate 7 (the Bomber's bomb pool size is `Bomber._bomb_pool_size()` = max(4, ceil(max_time / `min_run_period`)), not `pool_size_for()`, which sizes only the mine pool).
- Links: `projectiles.md` (its lifetime line links only ROUNDS and ROCKETS: add BOMBS); `documentation.md` §2 family row (`BOMBS.md` becomes a link); `gravity_field/HAZARD.md` is t20's (leave it). Index: row *Bombs and torpedo* (`enemy_ordnance`, today a link into `assault.md`) → `BOMBS.md`, no anchor, status `Implemented`; row *Bomber* checked.
- Both pages carry a status line, so the gate checks them from now on.

### 6.2 Carrier (t5)

Page: `assault/scenes/enemies/carrier/ENEMY.md` (469 lines, 55.8 KB, the largest), boss template; stays under *Enemy ships* in the index. Follow §2.4 (boss pages). Audit: `audit/enemies_a.md` → `## carrier` (full line-by-line mapping, repeated rules with the system page lines that already hold them, history, facts elsewhere, truth check).

- Carrier-specific content: the hangars (Design › Escorts, Stats, Implementation › Reinforcement bays), the side beam and the final ram (Design + Stats + Implementation), the engine-wake puff radius factor (the Carrier's value; `engine_wake/HAZARD.md` links it).
- Inbound: `destructible_parts.md` line for the Carrier (§2.4). Prose pointer in this page "swarm → *Screening …*": the Swarm page is converted later (t10), so write it as a plain link to `swarm_drone/ENEMY.md` without a heading; t10 may sharpen it.
- Let-go: do not touch `encounters.md` (t6 owns it). State the Carrier's `lose_radius` and `idle_radius` (`carrier_config.tres`; `carrier_brain.gd` builds its `AnchorIdle` with them) in Stats and link `encounters.md` for the rule.
- 13 plan pointers and 11 history headings go. Many phase 3 rows home in this page: re-home each heading you change.

### 6.3 Dreadnought (t6)

Page: `assault/scenes/enemies/dreadnought/ENEMY.md` (442 lines, 53 KB), boss template. Follow §2.4 (boss pages). t4 has already moved the torpedo facts to `assault/scenes/projectiles/enemy_ordnance/BOMBS.md`: link them, do not restate them. Audit: `audit/enemies_a.md` → `## dreadnought`.

- Two phase tracks, movement, weapons (incl. the torpedo tube: `launch_speed` 160, `charge_seconds` 1.0 in its Stats, mount scene `defense_turret/mounts/torpedo_tube_mount.tscn`, variant 10), engine wake, critical ram, interceptors from wrecked weapons, death: Design words + Stats + Implementation, rules by link (`boss_phases.md`, `destructible_parts.md`, `health_and_armour.md`, `wrecks_and_cover.md`, `hazards.md`).
- The unlabelled build-state block (lines 9–17) goes. `tests/README.md` (about line 342) points at this page's *Tests*: keep a `### Tests` heading or repoint it.
- Inbound: `destructible_parts.md` line for the Dreadnought (§2.4).
- **The let-go rule (this task alone).** `docs/game/systems/encounters.md` → *Ships that keep their own rules* (lines 59–60 at `3d46c7df`) says the Carrier, the Space Fortress, the Dreadnought and the Twin-Laser Drones have no leash and go home the moment the player passes the let-go range. Check all four brains: `carrier_brain.gd` (about 380), `fortress_brain.gd` (about 535; with `start_engaged` there is no leash) and `twin_laser_drone_brain.gd` (about 149) build an `AnchorIdle` with `lose_radius`, which returns at once past it; `dreadnought_brain.gd` (about 767) returns only after the player has been beyond `lose_radius` 1800 for `lose_seconds` 4.0, or when the hull is beyond `hunt_leash_radius` 1400 of its anchor (`dreadnought_config.tres`). Correct the paragraph in `encounters.md` yourself so it is true for each ship (a row in `migration/t6.md`, fate `wrong`, home `encounters → Ships that keep`); no discrepancy row is needed. Values stay on the element pages (the Dreadnought's here).
- The audit's one candidate for this page is fixed in the page.

### 6.4 Space Fortress (t7)

Page: `assault/scenes/enemies/space_fortress/ENEMY.md` (363 lines, 43 KB), boss template. Follow §2.4 (boss pages). Audit: `audit/enemies_a.md` → `## space_fortress`.

- Resolve the row *Space Fortress — a spoke's tip speed comes from `spin_rate`* in `docs/discrepancies.md` → *The document is wrong*: the setting is `beam_spin_rate` in `space_fortress_config.gd`. Write it so and remove the row.
- Fix candidate 2: the hull's health is the root `Health` reading the ShipConfig field `max_health` 1500 (the config comment says it mirrors `core_health`); write the Stats row with that setting.
- Fortress-specific content: the phase ladder (`BossPhaseDriver` and four `BossPhase` sub-resources), batteries, geometry weapons, reinforcements, EMP / homing / ward / tow, death. Difficulty section → words + per-level Stats.
- **Open *Undecided* row:** `level_1_layout.tscn` `StationAssault` (`enemies_cleared_timeout` 240): after 240 s of the fight the director frees the Fortress. The page states the fact (Design › Death or *How it ends*, value in Stats with its setting) and carries `> **Undecided:** whether the limit is a rule of the fight or a safety net`. Update the row's cell if it quotes the page's old wording.
- Unlabelled build-state block (lines 14–18) goes. Inbound: `destructible_parts.md` line for the Space Fortress (§2.4). Let-go: link `encounters.md` as t6 left it; state `lose_radius` and `home_radius` (`fortress_brain.gd` builds its `AnchorIdle` with them) in Stats.

### 6.5 Heavy Gunship (t8)

Page: `assault/scenes/enemies/heavy_gunship/ENEMY.md` (327 lines, 34.9 KB), boss template; stays under *Enemy ships*. Follow §2.4 (boss pages). Audit: `audit/enemies_a.md` → `## heavy_gunship`.

- Gunship-specific content: its parts and vents, its phases (`HeavyGunshipBrain`), the broadside wall, its lights, art, route use, spawn notes; the encounter tails go to Encounter use and Counterplay. Its `lose_radius` 1500 (`heavy_gunship_config.gd`) in Stats; the rule by link to `encounters.md`.
- New rows (candidates 3 and 4, in module pages outside this phase's conversions): `assault_levels.md` (about 457) says no Level 1 gunship uses `cannon` or `rear_missiles`, but the same page (about 487) and the layout's `CueVeryHard` give a Very Hard `cannon` cue at 2.6 s; `assault.md` (about 459) says every ramming scene authors `ContactHitBox` damage 20, but `heavy_gunship.tscn` authors 30. Re-check both in the code; add them under *The document is wrong* in `docs/discrepancies.md`.
- What a player weapon does to its parts (the Sniper Shot, the flank) is stated as today, no *Undecided* line.
- Inbound: `destructible_parts.md` line for the Heavy Gunship (§2.4).

### 6.6 Fighter (t9)

Page: `assault/scenes/enemies/fighter/ENEMY.md` (355 lines, 32.8 KB), enemy template. Audit: `audit/enemies_b.md` → `## fighter`.

- Fix candidate 9: its *Hub idle* text says a ring orbit, but `fighter_config.tres` ships `idle_profile` LOOP.
- Remove `FighterRouteActions` (the row *route action classes* in `docs/discrepancies.md` stays for t24, which removes it when no page names such a class).
- The verb stays "Can you evade its attack run?" word for word (the roster's *Roster at a glance* must match it).
- Prose pointers to renamed headings: `global_enemy_ai.md` (about 53) and `docs/enemy-roster.md` (about 127) "fighter → *Squad*": reword them to the new heading (one-pointer edits; t24 does the rest of the roster).

### 6.7 Gatling Interceptor and the rounds page (t9b)

Pages: `assault/scenes/enemies/gatling_interceptor/ENEMY.md` (214 lines, 18.4 KB), enemy template; `assault/scenes/projectiles/enemy_bullet/ROUNDS.md` (6.3 KB, already has a status line and passes the gate): links and the Design/Stats border only (no numbers in Design, every round's value in Stats with a setting, *Who fires them* names the launchers that exist). Audit: `audit/enemies_b.md` → `## gatling_interceptor` (and its notes on `ROUNDS.md`).

- Fix candidate 9: its *Hub idle* text says a ring orbit, but `gatling_interceptor_config.tres` ships `idle_profile` LOOP.
- Remove `GatlingRouteActions` (the row stays for t24).
- Prose pointers: the page's own "→ *Idle profile*" and `docs/enemy-roster.md` (about 263) "→ *Convergence fire*": reword them to the new headings (one-pointer edits).
- Enemy rounds are a weapon: an odd point goes under *Waiting for the weapon rework*, not *Undecided*.

### 6.8 Swarm Drone and Razor Drone (t10)

Pages: `swarm_drone/ENEMY.md` (270 lines, 22.7 KB) and `razor_drone/ENEMY.md` (243 lines, 20.8 KB), enemy template. Audit: `audit/enemies_b.md` → `## swarm_drone`, `## razor_drone`.

- Fix candidate 10: the Swarm's boost lead is the scaled config `boost_lead`, not `SWARM_BOOST_LEAD`.
- Move the Swarm's warning value (0.12 s) from `attack_warnings.md` Stats to the Swarm's Stats and leave a link there.
- *Screening its Carrier* gets a plain heading. The Carrier page (converted earlier, t5) links `swarm_drone/ENEMY.md` without a heading; you may add the new anchor to that one link.
- `attack_warnings.md` Stats is edited again later by t15 (the Hacker's warning): change only the Swarm's row.
- Remove the invented route action class names.

### 6.9 Missile Corvette and the rockets page (t11)

Pages: `missile_corvette/ENEMY.md` (211 lines, 20.9 KB), enemy template; `assault/scenes/projectiles/enemy_rockets/ROCKETS.md`: links, border, title. Audit: `audit/enemies_b.md` → `## missile_corvette` (and its notes on `ROCKETS.md`).

- The Corvette's rocket table moves to `ROCKETS.md` where it is missing there (compare first); the Corvette keeps its own launch values.
- `ROCKETS.md`: H1 `# Enemy rockets — the rockets of enemy ships` (or similar, not naming one launcher); `**Concepts:**` / a *Who fires them* line names the Missile Corvette, the rocket battery mounts (Heavy Gunship, Carrier, Space Fortress) and the Dreadnought's missile fan; Stats gain the per-level turn rates of the Cluster and Warhead rockets and `lead_max`, each with its setting (check the scripts). Nothing else in `ROCKETS.md` changes.
- Enemy rockets are a weapon: an odd point goes under *Waiting for the weapon rework* in `docs/discrepancies.md`, not *Undecided*.
- Remove the invented route action class name.

### 6.10 Ram Corvette and Support Ship (t12)

Pages: `ram_corvette/ENEMY.md` (225 lines, 20.7 KB) and `support_ship/ENEMY.md` (216 lines, 21.2 KB), enemy template. Audit: `audit/enemies_b.md` → `## ram_corvette`, `## support_ship`.

- Move the Ram plates' values and the Support Ship's repair, shield and regen (3.0 / 1.5 / 4.0, stated only there) from `health_and_armour.md` Stats to the two pages' Stats; leave links on `health_and_armour.md`.
- Fix candidate 11: the Ram page says it is immune to EMP, but an EMP zone or mine stuns it. State what happens; the *Undecided* row about it (in `docs/discrepancies.md`, about line 72) stays and the page carries its `> **Undecided:**` line.
- Fix candidate 9 for the Support Ship: its *Hub idle* says a ring orbit; the config ships ESCORT.
- What a player weapon does to the Ram's armour is stated as today, no *Undecided* line.
- Remove the invented route action class name (Ram).

### 6.11 Sniper, Bonus Drone and Salvage Drone (t13)

Pages: `sniper/ENEMY.md` (201 lines, 19.2 KB), `bonus_drone/ENEMY.md` (96 lines, 5.3 KB), `salvage_drone/ENEMY.md` (79 lines, 6.6 KB), enemy template. Audit: `audit/enemies_b.md` → `## sniper`; `audit/enemies_a.md` → `## bonus_drone`, `## salvage_drone`.

- The Bonus Drone's *Open Space variant* section is not a gate variant (no directory): it becomes *Design › Assault and Open Space* and Implementation, not `## Variants`.
- The Salvage Drone appears only in Open Space; its hub placement stays in `open_space.md` (link).
- Points (the Bonus Drone's bonus included) are only on `scoring.md`: link, do not state.
- Remove the Sniper's invented route action class name.

### 6.12 Mine Layer, mines and the minefield (t14)

Pages: `mine_layer/ENEMY.md` (183 lines, 21.3 KB), enemy template; `assault/scenes/projectiles/enemy_ordnance/mines/MINES.md` (69 lines, 7.9 KB), enemy weapon family template; `hazards/minefield/HAZARD.md` (63 lines, 5.2 KB), structure/hazard template. Audits: `audit/enemies_b.md` → `## mine_layer`; `audit/others.md` → §3 (minefield) and §5 (MINES).

- Depends on t4: `assault/scenes/projectiles/enemy_ordnance/BOMBS.md` exists and holds the `EnemyOrdnance` base (the contract, proximity poll, blast).
- `MINES.md`: 55 phase 2/3 rows home in its four headings (*Files*, *Variants*, *Rules every mine follows*, *Tests*): re-home each with `rehome.py`. Link `BOMBS.md` (mines share the `EnemyOrdnance` base) instead of restating the base.
- The minefield's mine values belong to `MINES.md`; the field's own exports and its measured enemy reactions stay on the minefield page (the measurements as test facts under Implementation).
- Attack-warning colours of mines only by link (`attack_warnings.md`).
- Mines are a weapon: an odd point goes under *Waiting for the weapon rework*, not *Undecided*. If a page states that allied fighters take no placed mine, it carries the open *Undecided* line of the row about `hazards.gd` `pulse_damage()` (that row is older and stays where it is).

### 6.13 Hacker Frigate, Jamming Structure and the EMP zone (t15)

Pages: `hacker_frigate/ENEMY.md` (243 lines, 25 KB; with the variant `hacker_disruptor` in `## Variants`), `jamming_structure/ENEMY.md` (168 lines, 14.3 KB; variants `sector_jammer`, `pulsed_jammer`), enemy template; `hazards/emp_zone/HAZARD.md` (36 lines), hazard template. Audits: `audit/enemies_b.md` → `## hacker_frigate` (section 8: the hijack pulse); `audit/enemies_a.md` → `## jamming_structure`; `audit/others.md` §3.

- **Hijack pulse** stays in the Hacker page: Design `### The Hijack Pulse` (behaviour and telegraph, no class names), Stats rows (speed 900 and `claim_radius` 16 from `hijack_pulse.gd`; lifetime 1.6 s / 1400 px from `hijack_pulse.tscn`; range, cap of three claims, telegraph and period from `hacker_frigate_config.tres`), Implementation › Weapons. The hijacked-rocket tuning (380 px/s, 1.6 rad/s, 2.5 s, arm 0.25 s / 60 px, 18 damage) is on `jamming_and_emp.md`: cut here, link there. The index row *Hijack pulse* links `hacker_frigate/ENEMY.md#the-hijack-pulse`.
- Move the Hacker's warning (1.6 s, `pulse_seconds`) from `attack_warnings.md` Stats and its lock per level from `jamming_and_emp.md` Stats to the Hacker's Stats (second table); leave links. 27 phase 3 rows home in *The Hijack Pulse*: keep that heading text (prefix match) or re-home.
- Variants keep `## Variants` (the gate): the Hacker Disruptor (`Implemented — placed nowhere` in its index row) and the two jammers each keep `` `<dir>` `` and their question sentence where the gate needs it (`sector_jammer` asks no question of its own: the unit test pins that). The 4 links to `jamming_structure/ENEMY.md#variants` stay valid.
- The EMP answers of the stationary enemies are a comparison on `jamming_and_emp.md`: the Jamming Structure's own answer gets one sentence and a link.
- The EMP zone's test trap (the `_element_radius()` sweep) stays in its page.
- The hijack pulse is an enemy weapon: an odd point about it goes under *Waiting for the weapon rework*, not *Undecided*.
- `attack_warnings.md` Stats: t10 already moved the Swarm's row; change only the Hacker's.

### 6.14 Twin-Laser Drones and Laser Tender (t16)

Pages: `twin_laser_drone/ENEMY.md` (224 lines, 23 KB) and `laser_tender/ENEMY.md` (221 lines, 21.8 KB), enemy template. Converted together because the Tender launches the twin wall and both pages tell it. Audit: `audit/enemies_b.md` → `## twin_laser_drone`, `## laser_tender`.

- The launched wall: the Twin page holds the rig and the wall; the Tender page holds the launch and links the Twin page.
- `BEAMS.md` belongs to t17, which adds the twin fairness row and the `sweep_arc_deg` / `sweep_rate` export rows; this task links `BEAMS.md` for the beam rules and changes nothing there (t17 runs after you).
- *Counterplay (IDEAS §6.10)* and *Assault (R8.18)* headings lose their tags.
- What the player's weapons do to the drones (HP in shots of each gun) is stated as today.
- Remove the invented route action class name (Twin).

### 6.15 Beams, Laser Emitter, Laser Fence and Laser Ray (t17)

Pages: `assault/scenes/projectiles/enemy_beams/BEAMS.md` (156 lines, 15 KB), enemy weapon family template; `laser_emitter/ENEMY.md` (64 lines), enemy template; `structures/laser_fence/STRUCTURE.md` (72 lines) and `hazards/laser_ray/HAZARD.md` (87 lines), structure/hazard template. Audits: `audit/others.md` §3, §4, §5; `audit/enemies_a.md` → `## laser_emitter`.

- `BEAMS.md`: title without "Phase 8"; the pulse ring keeps a section with a plain heading (for example `### Pulse ring`); repoint the index row *Pulse ring* (today `#pulse-ring-energyring-t3`). Keep the heading *The owner contract* (`.claude/rules/projectiles_hazards.md` links `#the-owner-contract`) or fix that rule in the same change. Add the twin fairness row and the `sweep_arc_deg` / `sweep_rate` export rows (from t16's audit). 26 phase 2/3 rows home in *Rules every beam follows*, *The owner contract*, *Exports*: re-home.
- Fix candidate 8: the fence beam warns for 0.8 s (`twin_beam.tscn` `telegraph_seconds`, not overridden), not 0.9 s, in `laser_emitter/ENEMY.md`, `laser_fence/STRUCTURE.md` and two places in `docs/enemy-roster.md`: the *Laser Emitter* cell of *Roster at a glance* (line 52 at `3d46c7df`, "0.9 s warning line") and the laser fence's *Scene* line (line 585, "0.9 s warning line first"). Change only those numbers (t24 cuts the rest of the roster). Run `grep -n "0\.9 s" docs/enemy-roster.md` afterwards: other 0.9 s values there (the Sweep Beam and Beam Cannon mounts, the Heavy Emplacement, the Hacker) belong to other weapons and are not the fence's; leave them unless you prove one wrong.
- `laser_ray`: the two headings named after exports get plain names; `hit_mask_override` 128 means allied fighters die in it too.
- `laser_fence`: *Build state* block goes; 27 phase 2/3 rows home in *Modes* and *What it is*.

### 6.16 Defense Turret and Turret Group (t18)

Pages: `defense_turret/ENEMY.md` (248 lines, 27 KB), enemy template; `structures/turret_group/STRUCTURE.md` (134 lines, 11.2 KB), structure template. Audits: `audit/enemies_b.md` → `## defense_turret`; `audit/others.md` §4.

- The mount table (all `TurretMount` variants, used by the heavy ships too) stays on the Defense Turret page under Implementation (for example `### Mounts`); `assault.md` and the heavy ships link it. 34 + 31 phase 3 rows home in *Mounts* and *Behaviour*: re-home.
- Turret Group: *Build state* and 12 history lines go; *Jammer link (Phase 20 t2)* gets a plain heading; its *Difficulty* → link + per-level values; presets stay under Implementation.

### 6.17 Heavy Emplacement, Power Source and Shield Generator (t19)

Pages: `heavy_emplacement/ENEMY.md` (85 lines), `power_source/ENEMY.md` (102 lines), `shield_generator/ENEMY.md` (115 lines), enemy template. Audit: `audit/enemies_a.md` → `## heavy_emplacement`, `## power_source`, `## shield_generator`.

- Each has a *Build state* line and plan pointers: remove. Each gains *Implementation › Tests*, *Files* and a Difficulty sentence where missing.
- The shield bubble rule → `health_and_armour.md`; the Shield Generator keeps its own values. EMP answers → one sentence + link.
- Keep every test function name the pages state (`test_turret_group.gd` functions, `test_base_enemy.gd::_AUTHORED_CONTACT_MODES`).
- **Open *Undecided* row:** `emp_blast_module.gd` `_stun_enemy()`: an enemy that does not answer EMP is disabled for the blast's duration and cannot be hit; in the game that is only the Power Source. The Power Source page states what an EMP Blast does to it and carries `> **Undecided:** whether the Power Source should stay hittable like every other enemy`. The row stays.

### 6.18 Hazards (t20)

Pages: `hazards/{small_asteroid, energy_anomaly, engine_wake, gravity_field, gravity_well, reactor_field, wreck}/HAZARD.md`, structure/hazard template; `big_asteroid/HAZARD.md` only its links. Depends on t4 (`gravity_field` links `BOMBS.md`). Audit: `audit/others.md` §3.

- `wreck` (215 lines, 16.8 KB) overlaps `wrecks_and_cover.md`: the rule goes there by link; its own scenes, lifetime, capital pieces, explosive wreck and debris values stay; needs `**On this page:**`. 5 phase 2/3 rows home in *Wrecks left by a death*.
- `engine_wake`: who leaves it by link (`boss_phases.md`, `destructible_parts.md`); the Carrier's puff radius factor is the Carrier's value (link).
- `gravity_field`: left by the gravity bomb → link `BOMBS.md`.
- `reactor_field`: left by an explosive wreck → `wrecks_and_cover.md`.
- `small_asteroid`: re-read the touch rule against `big_asteroid` (phase 3 corrected it: every enemy is hurt).
- `energy_anomaly`, `gravity_well`: pull rules → `hazards.md`.
- **Open *Undecided* row:** `hazards.gd` `pulse_damage()` reads only groups `enemies` and `player`, so allied fighters take no hull stress from wells, reactor fields or engine wakes and no blast from an exploding wreck. A hazard page that says who takes its damage states this and carries `> **Undecided:** whether allied fighters should take hull stress and blasts`. The row stays.

### 6.19 Race track pieces (t21)

Page: `assault/scenes/race/track/RACE_HAZARDS.md` (198 lines, 9.8 KB), race track piece template (t3). Audit: `audit/others.md` §2 (and §1 for the track mine).

- Pieces: race wall, race asteroid, race laser, dash panel, and new: **finish line** (`finish_line.gd`, `FinishLine`), **track obstacle** (`obstacle.gd`, `TrackObstacle`, `Implemented — placed nowhere`: no scene instances `obstacle.tscn`), **track mine** (`race/track/mine.gd`; its values `damage` 30, `arm_delay` 0.4, `trigger_radius` 46, `lifetime` 8, group `mines` move here from `bogomol/RACER.md`, which keeps only that Bogomol drops it and links here). The audit has the code facts for each. Whether the obstacle's hit also costs top speed: read `damage_reaction.gd` and `player_race_controller.gd`; if unproven, leave it out.
- Headings lose code names (`## Race wall`, `## Race asteroid`, `## Race laser`, `## Dash panel`, `## Finish line`, `## Track obstacle`, `## Track mine`). Repoint the inbound links: `docs/game-reference.md` (the seven rows of *Race track pieces*), `docs/game/systems/race.md` (about 253, `#dashpanel--boost-pad`), `docs/architecture/modules/assault.md` (about 564). The index rows *Finish line* and *Track obstacle* (today `not documented yet`) now link `RACE_HAZARDS.md#finish-line` and `#track-obstacle`, with their status labels.
- **Two open *Undecided* rows** (`docs/discrepancies.md`), both stay for the owner:
  - `race_asteroid.gd` `_ready()`, `race_asteroid.tscn` `ContactHitBox`: only `monitoring` is switched off, so a ship that grazes the asteroid short of its lethal `danger_size` still takes `contact_damage` 40. The page says today that "the contact box is disabled": correct it to what the code does (row in `migration/t21.md`, fate `wrong`) and add `> **Undecided:** whether a graze should hurt`. The row's cell quotes the page's old words: reword that cell to "the script's comment says the contact box is disabled" so it stays true; the row itself stays.
  - `dash_panel.gd` `_physics_process()`: the pad does nothing while it is above the top of the screen, so a rival far ahead of the player cannot use it. The *Dash panel* section states it and carries `> **Undecided:** whether the pad should serve a ship far ahead of the player`.
- The intro and *The hazard contract*: the rule of what one touch does (player fails the race, a rival is destroyed, shields do not help) → link to `race.md` → *What destroys a ship at once*; the code contract stays.
- **51 old sentences** of phase 3 task t22 survive only word for word here: each one you reword needs a row in `docs/plans/cmy7e55mf00izo32xr8unk4rf/migration/t22.md` (phase 3 `check_move.py list t22` names them). Keep true ones verbatim where they fit.

### 6.20 Racers (t22)

Pages: `assault/scenes/race/racers/{pacer, reacher, fang, isac, booster_gold, bogomol}/RACER.md` (2–8 KB each), racer template (t3). Depends on t21 (the track mine section). Audit: `audit/others.md` §1 (truth check by export).

- Resolve the six *document is wrong* rows by writing the code's values and remove them: Fang (`fire_cd` 1.4; first lunge after `initial_delay` 20 s, then one per `lunge_cooldown` 10 s; also `lunge_cruise` 1.0), Isac twice (`fire_interval` 0.25, about 16 damage per second, fires only at a ship ahead within `aim_tol` 120 of its line; prowl steers at the nearest pad ahead or holds its lane, nothing looks for clusters; the bullet-pool row's "sustain 0.12 s" goes), Booster Gold twice (`fire_cd` 1.0, dash `cooldown` 12, first dash after `initial_delay` 25 s; Isac's decay 14 is the lowest, not Booster Gold's 16), Bogomol (the mine is added to the `race_track` node at `to_local(drop_at)`; no `RaceWorld.track_y_for_screen_y`).
- Code comments (the only code edits of the epic): `race_participant.gd` `cruise_factor` comment says "Player ignores this" — the player's brake sets it every frame and the participant applies it; correct the comment and remove its row. `isac_prowl_state.gd` header comment says it seeks clusters; correct it (the Isac row names it).
- Shield charges: every scene has `permanent_charges = 10`; the Stats row states 10 and carries `> **Undecided:** …` (the row stays for the owner).
- Shared race rules (top speed gain, decay, loss per hit, pads, the dodge reflex, `RacerStateMachine`) → links to `race.md`. Each racer keeps its states, exports, HP, top speed, decay and weapon values.
- Inbound: `game-reference.md` *Track mine* row is repointed by t21. Write the good example into `docs/standards/templates/racer.md` (Pacer or the clearest page).

### 6.21 Ally Fighter (t23)

New page `assault/scenes/allies/ally_fighter/ALLY.md`, ally template (t3). Audit: `audit/others.md` §6 (code facts and where facts about it stand today).

- Values from `ally_config.tres` over `ally_config.gd` defaults (`bullet_damage` 20; the script falls back to 10 only without a config), the scene (layers, `ContactHitBox` damage 25), `ally_fighter.gd` (`speed` 100 when flying alone, own pool of 8). `aim_mode` is set but **no script reads it**: state it under Implementation; if a page claims the ally aims, correct it (fate `wrong`); if the intention is unclear, add a row under *Waiting for the weapon rework* (a weapon point, not *Undecided*).
- Bring home its facts from `assault.md` (about 69, 191, 234, 502), `global_combat.md` (about 49, 66), `global.md` (about 446), `waves_and_layouts.md` (about 176), `enemy_routes.md` / `assault_routes.md` (*Allies, asteroids and the Bonus Drone*): rules stay on system pages (who hits it: `projectiles.md`; spared by hazards and wrecks: `hazards.md`, `wrecks_and_cover.md`), code stays in module pages, ally-only values move here. The *Undecided* row "allied fighters take no hull stress, wreck blast or placed mine" is about it: the page carries the line.
- The comment "(Phase 15 t10)" in `ally_fighter.gd` stays (no row names it).
- Index row *Ally Fighter* (today `not documented yet`) → `ALLY.md`, status `Implemented`. `documentation.md` §2 *Ally* row loses "(later)" and links the page.
- Tests: run `grep -rl AllyFighter tests` and name in *Implementation › Tests* each file and what it pins about the ally. At `3d46c7df` the hits are `tests/integration/test_rail_baselines.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_contact_damage.gd`, `test_enemy_hurtbox_geometry.gd`, `test_config_instance_isolation.gd`, `test_player_bullet_lifetime.gd` (and `tests/README.md`); also check `grep -rln "ally_fighter\|allies" tests` for tests that use the group or scene (for example the beam and energy-ring tests). Every file you name must exist (`test_enemy_docs.gd`-style checks do not cover `ALLY.md`, so check by hand).
- The ally's gun is a weapon: state what it does today, with no *Undecided* line.

## 7. The roster (t24)

Page: `docs/enemy-roster.md` (837 lines, 68 KB). Runs after every conversion (t4–t23, through the chain). Audit: `audit/others.md` §8.

- **Keep**: the overview, *Roster at a glance* (gated: its verbs equal the `ENEMY.md` verbs), *First-pass roster* (gated: 13 rows), *How to Spawn Enemies*, each enemy's *Builder*, squad notes, GDScript examples and level-author config fields, *Non-Enemy Spawns* (builder lines; the Ally Fighter section links `ALLY.md`), *Hazard profile and wrecks* (a comparison table that names its fields), *Movement Types*, *Formation Types*, *Quick Rules* (cut what repeats a system page), *Assault route actions*.
- **Cut** from each per-enemy section what repeats the element page (*Movement*, *Shoots*, *Assault exit*, HP and score prose); each section opens with a link to its `ENEMY.md`. Compare before cutting: a fact found only here goes to the element page first.
- Headings lose "(Phase 8)", "(Phase 9)", "(Phase 11 boss)", "(Phase 12 hunting boss)"; repair every link to them (`grep -rn "enemy-roster.md#"`).
- *Enemy weapons* sends bombs and the torpedo to `BOMBS.md` (not to the Bomber and Dreadnought pages).
- Fix candidates 12 (the Razor's route actions leave out `pulse`) and 13 (`GatlingRouteActions` does not exist). When no living document names an invented `<Family>RouteActions` class any more (`grep -rnE "[A-Z][a-zA-Z]+RouteActions" --include=*.md` outside plan folders), remove the row *Enemy documents … route actions are classes*.
- **31 old sentences** of phase 3 tasks t18 (16) and t9 (15) survive only word for word here: each one you reword or cut needs a row in that phase 3 record (`check_move.py list t18` / `list t9` in `docs/plans/cmy7e55mf00izo32xr8unk4rf/`).
- The fence's warning (0.8 s) was corrected in two cells by t17 (lines 52 and 585 at `3d46c7df`); check that what you keep says 0.8 s.
- Report the size before and after.

## 8. Entry points and the last consistency pass (t25)

Runs after t24 (and so after every conversion).

- **Gate** (`tests/integration/test_docs_integrity.gd`, the only change to it after t1): add `test_every_element_document_has_a_status_line` (every `*.md` under `res://assault/scenes/`, at least 50 files with `BOMBS.md` and `ALLY.md`, has a `**Status:**` line, so the shape check now holds for all of them) and `test_the_combat_sections_link_a_page` (the real `docs/game-reference.md` gives no message from `_combat_row_messages()`). Keep t1's synthetic tests; `test_a_page_without_a_status_line_is_not_checked_yet` stays true as a test of the function. Update the test header, `tests/README.md` → *The documentation check* and the skill's *Check links* table to say the status line is now compulsory.
- **Index**: every row of the nine sections read once more: link, status equal to the page, sentence true and free of numbers.
- **Entry points**: `docs/README.md` (about line 32), `.claude/rules/enemies.md`, `projectiles_hazards.md` (BEAMS anchor), `tests.md`; `.claude/skills/game-documentation/SKILL.md` (about lines 71 and 146; templates list); `tests/README.md` (about 342 and 1238, and any heading of an element page it names); `docs/standards/templates/*` good examples point at converted pages (enemy: Fighter, Defense Turret; boss: Space Fortress, Dreadnought, Carrier; structure/hazard: Gravity Well, Wreck, Laser Fence; racer, track piece, ally, family: the converted pages); `documentation.md` §2 family row lists all five family pages.
- **Rule files** stay within 40 lines and 4,000 characters; a trap that fails without a message gets one line in the matching `.claude/rules/` file only when the conversions found one.
- **Discrepancies**: no row under *The document is wrong* names a converted page unless it is still true; every page with an open *Undecided* row carries its `> **Undecided:**` line (grep both ways).
- **Checks**: this phase's `check_move.py all` → `moves: ok`; phase 3 `check_move.py all`; phase 2 `check_migration.py coverage`; `pointers.py`; `grep -rn "docs/plans/\|docs/epics-done/" assault/scenes` empty.
- **Sizes**: a table of every converted page, before and after (characters), for the report.
- Write `migration/t25.md` (rows for index sentences you changed; three lists).

## 9. Closing: truth check, lookup and report (t26)

Depends on t25. As in phase 3 (`docs/plans/cmy7e55mf00izo32xr8unk4rf/lookup/` shows the format).

- **Truth check.** Sample at least 75 statements across all pages of this phase (every page at least one; Stats values and rules about equally), each checked against the code by a reader that did not write the page (subagents). Record in `docs/plans/cmy8mfnbl01czo32xx4s3sexz/lookup/truth.md`: statement, page, proof (file:line), verdict. Correct every wrong one (rows in `migration/t25.md`).
- **Fresh-reader lookup.** At least 60 questions drawn from the old text (`git show 3d46c7df:<page>`), spread over enemies, bosses, hazards, structures, racers, track pieces, families and the roster; readers who see only the living documents (not the plan folders) answer each with page and heading. Record found / partly / missed in `lookup/questions.md`; a miss is fixed where a reader would look (usually a link from the element page) and re-asked.
- **Dossier** `docs/epics-done/cmy8mfnbl01czo32xx4s3sexz/`: `PRD.md`, `SOURCES.md`, `REPORT.md` (per task what shipped; sizes; the record totals from the three lists of each record; corrections; rows added and removed; the lookup and truth-check results; known gaps: nothing played, sampled truth only). Append `## Phase 4 - as built (<date>)` to `docs/ideas/cmy68ho4g00wxqs2ygi46oxq3/DECISIONS.md`.

## 10. Discrepancies: who resolves what

| Row or candidate | Where | Task |
|---|---|---|
| Fang; Isac (2); Booster Gold (2); Bogomol | `RACER.md` pages | t22 fixes, removes the rows |
| `race_participant.gd` `cruise_factor` comment | code comment | t22 corrects, removes the row |
| Space Fortress `spin_rate` | `space_fortress/ENEMY.md` | t7 fixes, removes the row |
| Route action classes | enemy pages, roster | each enemy task removes its names; t24 removes the row |
| 1 bosses' let-go rule on `encounters.md` → *Ships that keep their own rules* | system page | t6 alone: checks the Carrier, Space Fortress, Dreadnought and Twin-Laser brains and corrects the paragraph (fate `wrong` in its record); no row |
| 2 Fortress hull health setting | its page | t7 fixes |
| 3 Level 1 gunship cue; 4 contact damage 20 vs 30 | module pages | t8 adds rows |
| 5 which ordnance bends in a pull | `hazards.md` | t4 corrects (row in its record, fate `wrong`) |
| 6 gravity bomb flight; 7 bomb pool size | Bomber page | t4 fixes |
| 8 fence warning 0.9 vs 0.8 | emitter, fence, roster lines 52 and 585 | t17 fixes |
| 9 hub idle ring vs LOOP / ESCORT | Fighter, Gatling, Support Ship | t9, t9b, t12 fix |
| 10 Swarm boost lead | Swarm page | t10 fixes |
| 11 Ram "immune to EMP" | Ram page | t12 fixes; the *Undecided* row stays |
| 12 Razor `pulse`; 13 `GatlingRouteActions` | roster | t24 fixes |
| Racers' 10 shield charges | racer pages | t22: stays open; pages carry the line |
| Fortress 240 s limit (`enemies_cleared_timeout`) | Space Fortress page | t7: stays open; page carries the line |
| Power Source disabled by EMP Blast | Power Source page | t19: stays open; page carries the line |
| Ram immune to EMP Blast, not to zones and mines | Ram page | t12: stays open; page carries the line |
| `race_asteroid` graze; `dash_panel` above the screen | `RACE_HAZARDS.md` | t21: stay open; the sections carry the lines; the graze row's cell is reworded so it no longer quotes the old page |
| allied fighters take no hull stress, blast or placed mine | Ally page, hazard pages that state it | t23, t20 (and t14 if `MINES.md` states it): stays open; pages carry the line |
| a new odd point about any weapon (player or enemy) | — | a row under *Waiting for the weapon rework*, never *Undecided* |

A new contradiction found in a page of the task: fix it there and list it under `## Corrected`. Found in a page of no task of this phase: add a row under *The document is wrong*.

## 11. Risks

- **Losing knowledge** in 600 KB of rewritten text. Guard: a row for every gone sentence (`check_move.py`), the three lists, the earlier records kept ok, and the closing lookup. The script proves presence only, not truth.
- **Wrong values copied forward.** Every Stats value is checked in the scene, `.tres` or script; t26 samples 75 again. Phase 3 found one rule in 25 wrong.
- **Record volume.** A full rewrite produces many rows; keeping true code sentences word for word in *Implementation* keeps it manageable. The four large ships are one task each; the Fighter is alone.
- **Gate fragility.** A `res://` path or a `test_*.gd` name written in an `ENEMY.md` is checked for existence by `test_enemy_docs.gd`; a status label differing from the index fails; a heading change breaks inbound links in the same run.
- **Order between tasks.** All tasks run one at a time in a `dependsOn` chain (t1 → t2 → … → t9 → t9b → t10 → … → t26), because the conversions share `docs/game-reference.md`, `docs/discrepancies.md`, system pages and the earlier records, and the record check compares with `HEAD`. Real content order inside the chain: t6, t14, t20 after t4 (`BOMBS.md`), t22 after t21 (track mine), t24 after every conversion. Cost: one stalled task stalls the rest; the board shows which, and a run that cannot finish continues in the next one.
- **Large pages.** The Carrier (56 KB) and the Dreadnought (53 KB) may need two runs; the notes and the working tree carry over.
- **Gate time** about 223.5 of 240 s: the new checks read files only.
- **Headless only.** Nothing is played; the pages cannot be checked against what the player sees.

## 12. Out of scope

- Any change to game behaviour, scenes, resource values or art; code changes other than the two comments of §6.20.
- Player weapons, ship modules, upgrades, pickups, missions, interactables, lore logs, player characters, Infiltration, and their templates (later phases).
- The hub map in `open_space.md` (positions stay there), splitting module pages or `tests/README.md`.
- A family page for turret mounts; a separate page for the hijack pulse.
- Settling *Undecided* rows: the owner decides.
- Stale code comments that no discrepancy row names (for example "(Phase 15 t10)" in `ally_fighter.gd`).

## 13. Response to feedback

The AI review of the first plan asked for changes (eight points). What changed:

| # | Point | Change |
|---|---|---|
| 1 | parallel conversions collide on shared files; the record check judges against `HEAD` | Both remedies. Every task depends on the one before (*For every task* → *One task at a time*; §1.3; §11), so the record check's `HEAD` is always the previous task's commit. The shared allow-lists are gone: the shape check switches on per page with its status line (§3.1), the combat-row check is tested on synthetic text by t1 and on the real index by t25 (§8), so no conversion edits the test. Cross-page edits have one owner each: the let-go paragraph (t6), the fence cells of the roster (t17), the `attack_warnings.md` rows (t10 the Swarm's, t15 the Hacker's), the four `destructible_parts.md` lines (one per boss, §2.4) |
| 2 | t14 links `BOMBS.md` without waiting for t4 | t14 depends on t4 (explicitly, besides the chain); §6.12 says so |
| 3 | boss sections point at sections their tasks do not get; two tasks extend a row they do not wait for | New §2.4 *Boss pages* holds what the four share (mapping, the `#parts` / `#parts-1` anchors, the parts lines); t5–t8 get it. §6.2–§6.5 no longer say "as §6.2" or "see §6.3". t6 alone owns the let-go rule: it checks all four brains the paragraph names (`carrier_brain.gd`, `fortress_brain.gd`, `twin_laser_drone_brain.gd` with `AnchorIdle`/`lose_radius`; `dreadnought_brain.gd` with `lose_seconds` and `hunt_leash_radius`) and corrects `encounters.md` itself |
| 4 | the bombs page would say the Bomber fires the torpedo and every bomb blinks | §6.1 corrected from the code: the Bomber's pools are gravity bomb, pursuit bomb and mine; the torpedo is fired only by the Dreadnought's tube; `warning_time` is 1.0 / 0.0 / 0.5 (gravity / pursuit / torpedo), so only two blink. The sentence in `2-research.md` § D is corrected too |
| 5 | three tasks exceed the 45 KB limit | t9 split: the Fighter (t9, §6.6) and the Gatling Interceptor with the rounds page (t9b, §6.7). The Carrier and the Dreadnought stay one page per task (a page cannot be half-shaped between commits once its status line switches the check on) and run under phase 3's rule: a run that cannot finish keeps its record and notes, the next continues (*For every task*, §2.4) |
| 6 | the shape check is too weak | §3.1 now also requires `**Concepts:**`, and `## Design`, `## Stats`, `## Implementation` in order (per piece in `RACE_HAZARDS.md`), and rejects `IDEAS §`, `epic §`, `plan §`, `Phase <n> t<n>` in the text; each fault has a synthetic failing case and the safe cases a passing one (§3.3) |
| 7 | the weapons decision was limited to player weapons without the owner | Applied as the scope states it, to enemy weapons too (*For every task* → *Weapons*; §1.3; §10), and listed as an owner choice with this default. Rows already under *Undecided* stay there |
| 8 | missing per-task hints | Named now: Undecided rows for t7 (Fortress 240 s, §6.4), t19 (Power Source, §6.17), t21 (race asteroid graze with its stale cell, dash panel, §6.19), t20/t23 (allied fighters); the roster's second fence line 585 (§6.15, t17); the Ally's tests by `grep -rl AllyFighter tests` (§6.21); t2's exact hit list including `test_enemy_docs.gd:4`, and that `tests/README.md` and the skill hold no tag (§4) |
