# Research — phase 4: combat content documents on the standards

Epic `cmy8mfnbl01czo32xx4s3sexz`, phase 4 of idea `cmy68ho4g00wxqs2ygi46oxq3`. Code and documents read at `dcde76d7` (2026-12-29).
What is in the repository: [1-context.md](1-context.md) and the audits in `audit/`. This file holds the scope check, the outside
findings, the approaches with their tradeoffs, and what the plan has to decide.

## Scope check

The scope was written from phase 3's report. Checked against the code, `DECISIONS.md` and the as-built reports; what changes:

| # | Scope says | What is true now | Change for the plan |
|---|---|---|---|
| S1 | Convert 25 `ENEMY.md`, 10 `HAZARD.md`, 2 `STRUCTURE.md`, 6 `RACER.md`, `RACE_HAZARDS.md`, `BEAMS.md`, `MINES.md` | Confirmed: none of them has a status line, a summary, a Concepts line or a Stats table with settings ([metrics](audit/metrics.md)). `big_asteroid`, `ROUNDS.md`, `ROCKETS.md` are on the shape. 33 documents name `docs/plans/` or `docs/epics-done/` (97 lines); 16 of them have a *Build state* block; 28 have history in headings | none |
| S2 | "Phase 2's `check_migration.py coverage` and phase 3's `check_move.py` stay ok" | **147 phase 2 rows and 517 phase 3 rows name a heading of these documents as their home**, and **82 old sentences survive only word for word** in `RACE_HAZARDS.md` (51, task t22) and the roster (31, t18/t9) ([others §7](audit/others.md)). Every conversion breaks them unless the homes are rewritten and rows are added to those tasks' records; an extra record file in phase 3's folder fails the script | **Added work:** each conversion task re-homes the earlier rows that point at the headings it changes, and adds rows to `t22.md`/`t18.md`/`t9.md` for the old sentences it rewords. Phase 3 did the same to phase 2's records |
| S3 | "Add a record of where removed text went, in the way of phase 3" | `check_move.py` takes its source commit and its pages as constants; a copy with `SOURCE` = this phase's start and `PAGES` = the 47 documents and the roster is a small change | The plan writes `check_move.py` for this phase beside its records, not a new tool |
| S4 | Finish line and track obstacle in `RACE_HAZARDS.md` | Also the **track mine** (`race/track/mine.gd`) is a track piece whose values sit only in Bogomol's `RACER.md`; its index row links a Bogomol anchor that the conversion removes | Move the track mine's values to `RACE_HAZARDS.md`; Bogomol links there; repoint the index row |
| S5 | Resolve the discrepancy rows (Fang, Isac ×2, Booster Gold ×2, Bogomol, `spin_rate`, route action classes, `cruise_factor` comment) | All confirmed in the code (racers: [others §1](audit/others.md); the two enemy rows: enemy audits). Fang's and Booster Gold's documents also omit a first-use delay and a cooldown that the rows name; Isac omits `aim_tol` | Unchanged; the conversions write the code's values |
| S6 | "In code only comments change, and only those a discrepancy row names" | The Isac row names the header comment of `isac_prowl_state.gd` as saying the same wrong thing | The plan decides whether that comment is in; default **yes**, because the row names it |
| S7 | New status lines | `test_docs_integrity.gd` compares an index row with the page's `**Status:**` line when the link has no `#`. Adding status lines switches this check on for ~45 rows | No change, but every task must set the label exactly as its index row; a cheap new check covers rows that link an anchor |
| S8 | `ROUNDS.md` and `ROCKETS.md`: links and borders only | **The draft of this row was wrong and is corrected here.** `EnemyRocket` scenes are fired by the Missile Corvette, by every rocket battery mount (`TurretMount.Variant.ROCKET_BATTERY` = 2: Heavy Gunship, Carrier, Space Fortress) and by the Dreadnought's missile fan (variant 9, `missile_fan_mount.tscn` runs the rocket battery script); the Gunship's and the Carrier's route actions use `EnemyRocketScenes` too. `ROCKETS.md` line 84 (*Implementation*) says so, but its H1 role "the Missile Corvette's ordnance" and its Concepts line name only the Corvette. The enemy audit B also finds the per-level turn rates of the Cluster and Warhead rockets and `lead_max` missing from its Stats | The border check of `ROCKETS.md` widens the H1 role (for example "— rockets of the enemy ships"), adds the four launchers to Concepts or a *Design* line, and adds the missing Stats rows. The plan decides whether an H1 change counts as "links and borders"; recommended yes, because the title is a wrong statement |
| S9 | Section 7 Stage 3: "create the missing pages" | Ally, finish line, track obstacle and the bombs/torpedo family; no other element of these nine index sections lacks a page | unchanged |
| S10 | `docs/enemy-roster.md`: cut per-enemy parts that repeat element documents | The roster is gated twice (*Roster at a glance* verbs; *First-pass roster (IDEAS §36)* with 13 rows); its section titles still carry "(Phase 8)", "(Phase 9)", "(Phase 11 boss)"; its *Enemy weapons* list sends bombs and the torpedo to Bomber and Dreadnought | unchanged; add the history titles and the weapons link to the work |
| S11 | "Space Fortress and Dreadnought on the boss template" | `documentation.md` §11 gives `boss.md` to a "Boss, or a large ship with parts and a phase ladder". The Carrier and the Heavy Gunship are such ships: modular hulls, parts that can be shot off, phases. Enemy audit A converts all four on the boss template. Both stay under *Enemy ships* in the index | The plan decides. Recommended: the Carrier and the Gunship take the boss template too, because §11 already says so, and their index section stays as it is |
| S12 | Bosses on the boss template | `boss.md` has no `## Design checklist (IDEAS §43)`, no combat verb and no `## Variants`. `test_enemy_docs.gd` requires the checklist and the verb in **every** `ENEMY.md`, and that includes the bosses. Only `enemy.md` is tested against the gate (`test_the_enemy_template_satisfies_the_enemy_gate`) | `boss.md` gains the checklist block and the verb line in the templates task, where the enemy template keeps them. Without this, a boss written to the template fails the gate. The cheap check is a second template test like the enemy one |

Phase 3 left nothing half done in these documents; no earlier decision is contradicted.

## Findings from outside the project

| Finding | Tradeoff | Typical values | Source |
|---|---|---|---|
| Reference and explanation are separate kinds of text; the common failure is reference that "grows expansive" with digressions on *why*, which leaves "explanatory material sprinkled into reference" and makes it harder to use while working. | Our *Stats* and *Implementation* are reference; *Design* is closer to explanation. Keeping them apart makes Stats short and greppable, but a reader who wants the reason must follow a link to *Design* or a system page. The rule "Stats is the only place with numbers" already follows this. | Lists, tables, classes, attributes → reference; "tell me more about …" → explanation | [Diátaxis: reference vs explanation](https://diataxis.fr/reference-explanation/) |
| Copying text instead of referencing one source makes duplication unavoidable; "version drift" is a structural problem, not a communication one: "Updates are made in one place and missed in another." | Links instead of copies (this phase's core move) keep one truth, but each element page then reads less well alone; the standard asks for pages "readable on their own". The compromise: one sentence of the rule in the element's own words plus a link, with every number and the full rule only on the owning page. | n/a (vendor article; practitioner opinion, not a study) | [MadCap: duplication and version drift](https://www.madcapsoftware.com/blog/why-documentation-and-learning-teams-are-solving-the-same-problem-separately/) (403 to WebFetch, read through `scripts/fetch-page.sh`) |
| Section links "change if headings are renamed or removed"; linters compute GitHub's slug (lower case, punctuation removed, spaces to dashes, `-1`, `-2` for repeats) and report a fragment with no heading. GitLab's docs pipeline checks anchor links on every change. | Our gate already does this (`test_docs_integrity.gd` → `_slugs()`), so a renamed heading fails fast. Prose pointers (`page.md → *Heading*`) and the earlier phases' record homes are not links and are not checked by the gate: they need `pointers.py` and the two record checks run by hand. Fewer renames = less repair; renaming headings that carry code names (`DashPanel — boost pad`) breaks 6 links at once. | GitHub slug rules; `-1` suffix for duplicate headings (matters when several per-piece sections share *Exports*) | [markdownlint MD051](https://github.com/DavidAnson/markdownlint/blob/main/doc/md051.md), [GitLab documentation testing](https://docs.gitlab.com/ee/development/documentation/testing.html) |
| Long design documents are not read: Librande's GDC talk argues readers stop after the first page or screen, and that wikis break the links between design elements; one-page designs "force concise design". | Supports the two-sentence summary, the Design section first and the size cut of the 40–56 KB boss pages. Against it: an AI reader greps rather than reads top-down, so detail in *Implementation* is cheap for it; the page is short in its *Design*, not overall. | "one page"; phase 3's own rule: an `**On this page:**` line above 100 lines | [Game Developer: One-page designs (GDC 2010)](https://gamedeveloper.com/design/video-one-page-designs) |
| Game wikis document each enemy with an infobox of fixed fields (health, type, drops) separate from a behaviour and strategy section; a page per entity with templates per entity kind (boss, monster, entity). | Matches a fixed *Stats* table plus *Design*; per-kind templates (boss vs enemy vs racer) avoid empty sections. Too many templates cost upkeep: the standard says a section that does not apply is left out, so racer, ally and track piece templates can be small variants of the enemy and hazard templates rather than new shapes. | Fields: name, image, type, health, behaviour, how to beat it | [Girls' Frontline wiki: EnemyUnit template doc](https://iopwiki.com/wiki/Template:EnemyUnit/doc), [Binding of Isaac wiki: entity templates](https://bindingofisaacrebirth.wiki.gg/wiki/Category:Entity_templates) (search snippets only; not opened) |

The last row rests on search snippets only; the other four sources were read.

## Approaches

### A. How to remove repeated shared rules

| Approach | For | Against |
|---|---|---|
| **A1. Delete the section, leave one link in Concepts** | shortest pages | a reader of one ship no longer learns what *this* ship does on a route or in a squad; phase 3's lookup showed readers find a fact only when the element page links the page that holds it |
| **A2. Keep a short element-specific paragraph under the template heading (*Route actions*, *Encounter use*, *Difficulty*), with the shared rule replaced by a link** (recommended) | the template already has those headings; element values (its actions, its per-level values) stay; the rule is told once | the writer must judge what is shared; needs a per-section "already on the system page?" check (the enemy audits did this per section) |
| A3. Move everything to the system pages | one place | breaks the border "values of one element stay in its document"; system pages grow into rosters |

### B. Order of work

| Approach | For | Against |
|---|---|---|
| **B1. Infrastructure first** (templates, the phase-4 record check, the re-home helper, the new gate checks in *warning* form or with an allow-list), then conversions by family, then index, roster and closing (recommended) | every conversion task uses the same tools; the new gate checks can be switched to strict in the last task when all pages pass | the first task produces no converted page |
| B2. Convert first, add checks at the end | early visible progress | each task invents its own record and re-home method; the strict checks would fail at once on unconverted pages, so they could only arrive last anyway |

The new gate checks (no plan pointers, no history in headings, a status line) fail on unconverted pages. Either they start with an
allow-list of unconverted documents that each task shrinks, or they arrive in the last task. An allow-list makes each task prove its own
page and is cheap (a constant array).

### C. The two history headings of the enemy gate

| Approach | For | Against |
|---|---|---|
| **C1. Rename both** (`## Design checklist`, `## First-pass roster`) in one small task with the test constants, the synthetic test text (`| §36 entry | Scene |`), the template, the 25 documents (one line each), the skill and `tests/README.md` (recommended) | the writing rules forbid history in headings; the scope allows it "in step with the test"; one task, mechanical | touches every `ENEMY.md` once more. Two earlier record rows name `→ Design checklist` as home; the prefix match keeps them valid after the rename |
| C2. Keep them | no churn | the only history left in every enemy page; contradicts §9 of the writing rules |

The renamed first-pass section: its table is history of an idea ("the idea's recommended first pass"); the gate checks only that it names
13 existing scenes. Keep the table (the gate needs it), retitle it, and say in one sentence what it is.

### D. Hijack pulse and bombs/torpedo

**Bombs and torpedo: one page `assault/scenes/projectiles/enemy_ordnance/BOMBS.md` (recommended).**

- The code decides the name. In `energy_torpedo.tscn` the torpedo is `kind = 2`, that is `EnemyOrdnance.Kind.PURSUIT_BOMB`: a second
  pursuit bomb scene with 120 health, a longer steer and a slower turn. So "bombs" covers all three. `ORDNANCE.md` would read as the whole
  folder, and the folder holds `mines/` as well.
- `mines/` stays a child folder with `MINES.md`. `EnemyMine extends EnemyOrdnance`, but the mines have their own variants, pages and
  tests. `BOMBS.md` links to `MINES.md` and holds no mine values.
- Who uses them: the Bomber drops the gravity bomb and the pursuit bomb, and lays mines (its three pools are `GravityBombPool`,
  `PursuitBombPool` and `MinePool`, `bomber.gd`); it never fires the torpedo. The energy torpedo is fired only by the Dreadnought, through
  `TorpedoTubeMount` (`TurretMount.Variant.TORPEDO_TUBE` = 10, authored only in `dreadnought.tscn`). Only the gravity bomb (`warning_time`
  1.0) and the torpedo (0.5) blink a warning; the pursuit bomb's `warning_time` is 0.0. (Corrected at the re-plan, 2026-12-29.) The Mine Layer uses only `mine.tscn`. No other element
  uses them.
- Sources of the facts to move, not copy:
  - `bomber/ENEMY.md` lines 64–67, 85 and 146.
  - `dreadnought/ENEMY.md` lines 188, 201–223, 239–242, 304, 400 and 430–431.
  - `assault.md` lines 214–223 (leave one line of code description and a link) and 287–288.
  - The values are in [enemies_a.md › Ordnance family page](audit/enemies_a.md), which also has a draft outline.
- Elements keep their own parts. The Bomber's drop overrides, set at `drop()` from `bomber_config.gd`, stay in the Bomber's Stats, and
  `BOMBS.md` says the dropper may set them. The torpedo tube's `launch_speed` 160 and `charge_seconds` 1.0 are mount settings: they stay
  in the Dreadnought's Stats, and `BOMBS.md` links to them.
- Pages that must change with it:
  - `projectiles.md`: its lifetime line links only to ROUNDS and ROCKETS; add the new page.
  - The index row *Bombs and torpedo*, which today links `assault.md#projectiles--bullet-pool`.
  - The roster's *Enemy weapons* list.
  - `gravity_field/HAZARD.md`.
  - `documentation.md` §2, the "Enemy weapon family" row.

**Hijack pulse: stays a section of `hacker_frigate/ENEMY.md` (recommended; both audits agree).**

- It has one firer. `HijackPulse` (`assault/scenes/projectiles/hijack_pulse/`) is fired only by the Hacker Frigate's brain. The Hacker
  Disruptor shares that script but is placed nowhere. `global_hazards.md` calls the dart "its one claimer".
- The pulse has few values of its own: speed 900, `claim_radius` 16, lifetime 1.6 s / 1400 px. The range, the cap of three claims, the
  telegraph and the period are Hacker config values, so they fit the Hacker's Stats with the Setting `hijack_pulse.tscn` / `.gd`.
- The player-side rule already has its home. `jamming_and_emp.md` › *Hijacked rockets* holds what a hijacked rocket does, the Barrage
  exception and the lock, and its Stats hold the hijacked-rocket tuning. The Hacker document repeats that tuning (380 px/s, 1.6 rad/s,
  2.5 s, arm 0.25 s / 60 px, 18 damage), so it is cut there and replaced by a link.
- Against: it would be the only enemy weapon without a family page. That is acceptable, because the writing rules give a weapon its own
  page only when several elements share it.
- Work this needs:
  - Rename the history heading `### The Hijack Pulse (§2.11, t9)`.
  - Give the index row *Hijack pulse* (`game-reference.md:94`) the new anchor.
  - Record the decision in `documentation.md` §2: an enemy weapon with one firer lives in that firer's document.

### Discrepancy candidates the audits found

None of these has a row yet. Each needs a re-check by the task that converts the page, then a row, or the fix if the page is in scope.

| # | Where | Document says | Code |
|---|---|---|---|
| 1 | `encounters.md` 59–60 | the bosses have no leash and go home the moment you pass the let-go range | `dreadnought_brain.gd:767`: it waits `lose_seconds` 4 beyond `lose_radius`, and also returns past `hunt_leash_radius` 1400 (Carrier and Fortress not checked) |
| 2 | `space_fortress/ENEMY.md` 27 | hull HP is `core_health` 1500 on the root `Health` | the root `Health` reads the ShipConfig field `max_health` 1500; the config comment says it "mirrors `core_health`" |
| 3 | `assault_levels.md` 457 | no Level 1 gunship uses `cannon` or `rear_missiles` | the same page (487) and the layout's `CueVeryHard` give a Very Hard `cannon` cue at 2.6 s |
| 4 | `assault.md` 459 | every ramming `.tscn` authors `ContactHitBox` `damage = 20` | `heavy_gunship.tscn` authors 30 |
| 5 | `hazards.md` 61 | guided rockets and gravity bombs bend in a pull | pursuit bombs and the energy torpedo bend too (`hazard_pull_scale()` 1.0 for every non-mine kind) |
| 6 | `bomber/ENEMY.md` 66 | the gravity bomb flies straight and ends at 16 s / 1800 px | it bends in pulls, blasts at the aim distance + 120 px, and leaves a gravity field |
| 7 | `bomber/ENEMY.md` 65 | bomb pools follow `EnemyOrdnanceScenes.pool_size_for()` | `Bomber._bomb_pool_size()` = max(4, ceil(max_time / `min_run_period`)) |
| 8 | `laser_emitter/ENEMY.md` 53, `laser_fence/STRUCTURE.md` 21, 28, `enemy-roster.md` 52 | the fence beam warns for 0.9 s | `twin_beam.tscn` `telegraph_seconds = 0.8`, not overridden (BEAMS.md says 0.8) |
| 9 | `fighter`, `gatling_interceptor`, `support_ship` *Hub idle* | they orbit in a ring | their configs ship LOOP, LOOP and ESCORT |
| 10 | `swarm_drone/ENEMY.md` | the boost lead is `SWARM_BOOST_LEAD` | the code uses the scaled config `boost_lead` |
| 11 | `ram_corvette/ENEMY.md` | immune to EMP | an EMP zone or mine stuns it (see the Undecided row at `discrepancies.md:72`) |
| 12 | `enemy-roster.md` 296 | Razor route actions | leaves out `pulse` |
| 13 | `enemy-roster.md` 258 | `GatlingRouteActions` | no such class: the known *route action classes* row, extended to the roster |

The audits found more facts that live outside the element documents: about 59 for batch A, about 53 for batch B, and the racers' in
[others §1](audit/others.md). The most common are `threat_cost`, which no `ENEMY.md` states, the hub coordinates and patrol, the EMP
answers, and the wreck profiles. Three system pages break the borders by holding one element's values: `attack_warnings.md` (Hacker
1.6 s, Swarm 0.12 s), `health_and_armour.md` (Ram plates; Support Ship repair and shield, and its regen 3.0 / 1.5 / 4.0 is stated
only there) and `jamming_and_emp.md` (the Hacker lock per level). The plan decides whether these move to the element pages, which the
borders require, and leaves a link on the system page.

**Text repeated across many enemy documents** (audit B; it is the cheapest cut):

- The *Encounter lifecycle* paragraph is byte-identical in 11 files, and every number in it is on `encounters.md`.
- The two-paragraph *Assault: route actions* block is in 12 files.
- "Route … stay Normal" opens 10 *Difficulty* sections, and `difficulty.md` already says it.
- The idle-profile sentence is in 4 files, and the hangar-child ESCORT paragraph in 3.
- The known gap "the attack can start off-screen" is in 7 files.
- Points are in most Stats tables, but points belong only on `scoring.md`.

Inbound anchored links that break:

- 4 links from `destructible_parts.md` 148–151 to `#parts-modules-enemymodules-modularhull-beside-them`.
- `BEAMS.md#pulse-ring-energyring-t3`.
- The Bogomol track mine anchor.
- 6 links into `RACE_HAZARDS.md`.
- 2 links into `BEAMS.md`. One of them, `#the-owner-contract` from `.claude/rules/projectiles_hazards.md`, survives if the heading is kept.

Five prose pointers name enemy headings that will be renamed. The gate does not see them; `pointers.py` does.

### E. Keeping the earlier records ok

| Approach | For | Against |
|---|---|---|
| **E1. Each task rewrites the *Home* cells of the phase 2/3 rows that point at headings it renamed, and adds rows to the owning phase 3 record for old sentences it reworded; both checks run before the task ends** (recommended) | what phase 3 did for phase 2; keeps the earlier records truthful; a 30-line helper (old heading → new heading per page, applied to both folders) makes it mechanical | edits files in older plan folders; must not touch their other cells |
| E2. Keep every old heading and old sentence word for word | no record edits | defeats the conversion |
| E3. Freeze the earlier checks (declare them closed) | no work | the scope says they stay ok |

## Risks the research found

- **Wrong values copied into Stats.** The racers' audit found three documents with wrong values; the enemy audits list new candidates. A
  converted Stats table is checked value by value against configs (`.tres` over `.gd` defaults) — the racer script shows it is cheap.
- **The status check switches on** for every whole-page row once its page has a status line; a mismatch fails the gate in the task that adds
  the line.
- **The 82 word-for-word sentences** in `RACE_HAZARDS.md` and the roster are easy to reword without noticing; `check_move.py all` catches it,
  but only if run.
- **Large boss pages.** Carrier, Dreadnought and Space Fortress (43–56 KB) each need a task of their own; their phase 2/3 record homes are many.
- **The gate cannot tell a true sentence from a false one** (phase 3: 1 in 25 rules was wrong). The closing truth check and fresh-reader
  lookup of phase 3 are the only guard; repeat them.
- **Gate time** 223.5 of 240 s: new checks must read text only, never instance scenes.

## Testing requirements

- Existing: `test_enemy_docs.gd` (9 tests) and `test_docs_integrity.gd` (29) pass after every task.
- New cheap checks in `test_docs_integrity.gd`, each with a synthetic failing case: no `docs/plans/`, `docs/epics-done/` or `Build state` in an
  element or family document; no history pattern in their headings; a status line in each; status of rows that link an anchor; every row of
  the nine sections links a page that exists (no `not documented yet` left there).
- Outside the gate, run by each task: the phase-4 `check_move.py <task>`, phase 3 `check_move.py all`, phase 2 `check_migration.py coverage`,
  `pointers.py`.
- Closing: a truth check of sampled Stats rows and rules against the code, and a lookup by fresh readers as in phase 3.
