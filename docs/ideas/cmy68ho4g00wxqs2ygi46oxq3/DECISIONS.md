# Decision log — Project Documentation & Development Standards Overhaul

Shared across every phase of this idea. Append only; each phase owns its own section.

## Phase 1 - Documentation foundation: audit, target structure, writing standards, game reference index and docs skill (2026-12-28)

Plan: `docs/plans/cmy68mrz002q7pk2xlnkzetnm/3-plan.md`; audit: `1-context.md` beside it. Decisions marked (owner) are defaults the
owner can still change when approving the plan.

**Where documents live** (owner)
- An element with its own scene folder has its document there: `ENEMY.md` (bosses too), `HAZARD.md`, `STRUCTURE.md`, `RACER.md`, later
  `ALLY.md` and `PLAYER.md`. Everything else is `docs/game/<category>/<id>.md`, category `weapons` / `upgrades` / `pickups` /
  `interactables` / `missions` / `systems`, id as in the code.
- Shared pages: one page per destination (`edelia`, `voeter_k05m`, `fortuna_station`) with a section per mission; lore logs on the page of
  `info_log_interactable`; race track pieces in `RACE_HAZARDS.md`; one page per enemy weapon family beside its scenes.
- No redirect stubs. `docs/plans`, `docs/epics-done`, `docs/ideas` and `docs/architecture` do not move.
- Each fact has one home: element document; `docs/game/systems/` for shared rules of play; `global.md` for shared components; `PROJECT.md`
  for code conventions; `tests/README.md` for tests; dossiers for history.

**Entry points**
- `docs/README.md` (map), `docs/game-reference.md` (index of content), `docs/standards/documentation.md` and `docs/standards/templates/`
  (`enemy`, `boss`, `structure_hazard`, `weapon`, `pickup`, `upgrade`, `system`), `docs/discrepancies.md`.
- `PROJECT.md` stays the hub for code; the game reference is the hub for content.

**Shape of a document**
- Title with role, `**Status:**`, two-sentence summary, `**Concepts:**`, then `## Design`, `## Stats` (the only place with numbers, each with
  its setting), `## Implementation`, optional `## Proposals`. One file per element; design has no class or file names.
- Enemy documents also keep the exact headings `test_enemy_docs.gd` requires.
- Status labels, exactly four: `Implemented`, `Experimental`, `Designed, not implemented`, `Proposed`; a note may follow ` — `.
  "Not play-tested" is a known gap, not a status. Undecided points: a line starting `> **Undecided:** `.
- Infiltration is `Experimental`; the race is `Implemented — cannot be opened from the hub`; the Voeter K05M assault mission, a menu entry
  without a level, is `Proposed` (owner).
- Documents link to each other with real links. A page that does not exist yet is named in backticks; whoever creates it makes the links.

**The index**
- Four columns: Name with the code id, What it is, Status, Document. No numbers in the sentences.
- The next phase's work list is every row that says `not documented yet`, plus every row whose link goes into `docs/architecture/` or
  `SHIP_MODULES.md`. Variants and race track pieces share a page for good.

**The check**
- `tests/integration/test_docs_integrity.gd`: links and headings in all living documents, one index row per id in the code's lists and
  folders, statuses, the enemy template against the enemy gate, and base points in the scoring page. Gameplay systems, enemy weapon
  families, missions and lore logs are not swept. It cannot tell whether a sentence is true.

**The skill** (owner)
- `game-documentation` replaces `updating-project-docs`. Procedures live in the skill, rules in `docs/standards/`.
- One line of the running weapon-loadout plan is changed to the new skill name.

**Discrepancies**
- Documents that are wrong are recorded, not fixed, except the ones this phase converts or whose link is broken. Where the game may be the
  wrong side, the row is *Undecided* and the owner decides (six cases, and the racers' 10 shield charges).

**Deferred to later phases**
- Writing and moving element documents, splitting `SHIP_MODULES.md`, archiving `docs/superpowers` and `docs/race-improvements`.
- Templates for racers, missions, interactables, allies and player characters (their homes are decided).
- Shrinking `CLAUDE.md` (this phase only adds pointers), `.claude/rules/`, and the tracked personal files
  `.claude/settings.local.json` and `.claude/worktrees/`.
- Coding standards: `docs/standards/gdscript.md`, written for **Godot 4.6** (the project's version), not 4.5.

## Phase 1 - as built (2026-12-28)

Full report: `docs/epics-done/cmy68mrz002q7pk2xlnkzetnm/REPORT.md`.

**Built**
- `docs/README.md`, `docs/standards/documentation.md`, `docs/standards/templates/` (seven), `docs/game-reference.md` (143 rows),
  `docs/discrepancies.md`, `.claude/skills/game-documentation/SKILL.md` (replaces `updating-project-docs`),
  `tests/integration/test_docs_integrity.gd` (17 tests).
- Proof documents: `assault/scenes/hazards/big_asteroid/HAZARD.md` and `docs/game/systems/scoring.md` (was `docs/scoring_guide.md`).
  `docs/game/systems/` is the only folder under `docs/game/` so far.
- Pointers in `CLAUDE.md`, `PROJECT.md` and `game-structure.md`.

**Deviations from the plan**
- Structure, labels, markers and names are as planned above, and the owner defaults were built.
- The skill challenges' start times come from the level layout's events, not from `SkillChallengeResource`.
- The structure and hazard template gained a *How it works* heading.
- **The planned home of lore logs is wrong:** no interactable shows them (`lore_log_pickup.gd` collects them, the pause menu's
  `lore_log_list.gd` shows them). The writing rules still say otherwise (a row in `docs/discrepancies.md`). The index links all three
  logs to `global.md`. The next phase chooses their page and corrects the rules.

**Counts for the next phase**
- Index rows: 143. `not documented yet`: 8 (Ally Fighter, finish line, track obstacle, five main weapons). Linking into
  `docs/architecture/` or `SHIP_MODULES.md`: 76 (59 module documents, 16 `SHIP_MODULES.md`, 1 `PROJECT.md`). Work list: 84 rows.
- Open discrepancies: 43 (28 document wrong, 15 undecided and waiting for the owner). The per-section table is in the report.

**Gaps left**
- No element document was written or moved; no templates for racers, missions, interactables, allies or player characters.
- The check does not sweep index sections without a list in the code, or the skill's own links. It cannot tell whether a sentence is true.
- `CLAUDE.md` is not reduced; no `.claude/rules/`; no coding standards (to be written for Godot 4.6).

## Phase 2 - Claude Code harness and code standards: a short CLAUDE.md, scoped rules and Godot 4.6 coding rules (2026-12-28)

Plan: `docs/plans/cmy6kycm3006vo32xi7nityas/3-plan.md`; audit and research beside it. Decisions marked (owner) are defaults the owner
can still change when approving the plan.

**What goes where**
- `CLAUDE.md` holds only what every session needs before it opens a file: orientation, code graph, the three skills, gate, git, the traps that
  cross every area and give no error. At most 200 lines and 12,000 characters, checked by the gate (owner).
- General code rules have one home, `docs/standards/gdscript.md`. This replaces phase 1's interim home, `PROJECT.md` → *Conventions*. Its 14
  numbered headings are fixed, because other files link to them.
- `.claude/rules/` holds seven reminders with `paths`: `gdscript`, `scenes_resources`, `tests`, `enemies`, `projectiles_hazards`, `levels`,
  `open_space`. A rule gives instructions and links, never values and never a fact without another home. At most 40 lines and 4,000 characters
  each. No rule without `paths`; no rule for documents.
- `PROJECT.md` is not a destination for new text. *Conventions* keeps its heading and 25 bullets about single systems until the phase about shared
  systems moves them; they may not grow.

**Coding standards**
- Written for Godot 4.6. Five rules are new (owner): code lines up to 100 characters and comments up to 120, a script past 500 lines is a signal to split, `global/` does not
  name code of a mode, comments without project history, no abstraction before a second user. They hold for new and changed code and are advice, not checks.
- On the page a rule without a mark is existing practice with an example in the code; `(Godot)` marks the engine's guidance the project does not fully
  follow, `(new)` a rule of this phase.
- Existing code that differs is listed in section 14 of the page. It is not refactored to comply.

**The migration**
- Source is `CLAUDE.md` at commit `1142efbe`. Every line has a row in `docs/plans/cmy6kycm3006vo32xi7nityas/migration/<area>.md`, with one of six
  fates: `already there`, `merged`, `moved`, `history`, `wrong`, `stays`. Later phases can use the records to find where a fact went.
- A row quotes the first words of its passage, stands for at most 1,000 characters and names a page and heading that exist; `check_migration.py` beside
  the records checks this.
- Copy first; the old file is replaced only when the check passes for the whole file.

**The check**
- `tests/integration/test_docs_integrity.gd` also reads the links in `.claude/skills/` and `.claude/rules/`, the form of each rule's
  `paths`, and the sizes. Never raise a limit to pass it.

**The skills**
- `feature-workflow` sends every implementation to the coding standards, and reviewers check against them. `game-documentation` allows a change to
  `CLAUDE.md` only for an instruction every session needs.

**Personal files** (owner)
- `.claude/settings.local.json` and `.claude/worktrees/` leave the repository and are ignored.

**Deferred**
- Splitting `assault.md`, `global.md` and `tests/README.md`; the system bullets in `PROJECT.md`; typing the last untyped declarations and switching on
  Godot's warning; splitting the long enemy brains; the board's own prompt, which only the owner can change.

## Phase 2 - as built (2026-12-28)

Full report: `docs/epics-done/cmy6kycm3006vo32xi7nityas/REPORT.md`.

**Built**
- `CLAUDE.md`: from 611 lines and 118,063 characters to under 100 lines and about 7,000 characters. The gate fails above 200 lines or
  12,000 characters.
- `docs/standards/gdscript.md`: 14 numbered headings, Godot 4.6. It is the home of general code rules.
- `.claude/rules/`: `gdscript`, `scenes_resources`, `tests`, `enemies`, `projectiles_hazards`, `levels`, `open_space`.
- `tests/integration/test_docs_integrity.gd`: now 26 tests; also reads the links of skills and rules, the form of each rule's `paths`, and
  the sizes.
- The `feature-workflow`, `game-documentation` and `pixel-art-generation` skills point to the standards.
- `.claude/settings.local.json` and `.claude/worktrees/` left the repository and are ignored.
- Migration records, one row per passage of the old file: `docs/plans/cmy6kycm3006vo32xi7nityas/migration/`, checked by
  `check_migration.py` beside them. The old file is `git show 1142efbe:CLAUDE.md`.
- Proved at closing: only `CLAUDE.md` loads at the start, all seven rules load on a matching read, the four project skills are listed.

**Deviations from the plan**
- Decisions above hold, with the owner defaults.
- `CLAUDE.md` differs from the draft: only spawn, formation and `WaveBuilder` offsets are design units; it names `MINES.md` and `BEAMS.md`;
  it says an element's page holds its test traps and is read before writing a test.
- The closing lookup of 20 old facts found 9 at first, 1 partly and 10 not: nothing was lost, but the facts stood under headings or on
  pages a session would not choose. They were moved or completed where a reader looks (see the report).
- The coding standards said racers use `StateMachine`. They use `RacerStateMachine`, on the physics tick. Corrected.

**What later phases must know**
- A new fact goes under the heading that somebody doing that work would open. A fact that stands on the right page under an unrelated
  heading was missed in the lookup.
- When text moves or a heading is renamed, `check_migration.py coverage` reports rows that name a place that is gone. It is not part of
  the gate.
- `PROJECT.md` → *Conventions* still has 25 bullets about single systems (most of the page). The phase about shared systems moves them.
- Page sizes, characters, before → after this phase: `PROJECT.md` 79K → 60K, `assault.md` 167K → 171K, `global.md` 191K → 194K,
  `open_space.md` 89K → 93K, `tests/README.md` 214K → 223K.

**Gaps left**
- No element or system document was written; no module page was split.
- Only 20 facts were looked up; others may stand under headings a session would not choose.
- A rule does not load for `sed`, a search, the code graph or the Godot MCP.
- Whether sessions work better with the short file is not measured.
- The board's prompt still tells tasks to read `PROJECT.md`; only the owner can change it.

## Phase 3 - Combat and level systems: one page per shared rule, and the module documents reduced to code (2026-12-28)

Plan: `docs/plans/cmy7e55mf00izo32xr8unk4rf/3-plan.md`; context, research and two audits beside it. Decisions marked (owner) are the
owner's words or defaults the owner has seen and left unchanged.

**System pages**
- Sixteen pages in `docs/game/systems/`: `health_and_armour`, `projectiles`, `attack_warnings`, `hazards`, `wrecks_and_cover`,
  `jamming_and_emp`, `destructible_parts`, `boss_phases`, `squads`, `enemy_behaviour`, `waves_and_layouts`, `enemy_routes`,
  `skill_challenges`, `difficulty`, `encounters`, `race`. `projectiles`, `attack_warnings` and `enemy_behaviour` are new rows of the index.
- Borders: who can hit whom only on `projectiles`; light colours only on `attack_warnings`; leash, search, return home and the hub's
  numbers per difficulty only on `encounters`; difficulty factors only on `difficulty`; points only on `scoring`.
- A value of one element stays in its document. A system page's *Stats* holds what the shared part owns; a comparison table names the
  setting of each value.
- Every system page has exactly one row under *Gameplay systems*, linked without a heading. The gate checks it.
- A page longer than 100 lines has a line `**On this page:** ` with links to its main headings.

**Module documents** (flat files in `docs/architecture/modules/`)
- `assault.md` gives up `assault_levels.md` and `assault_routes.md`; `global.md` gives up `global_combat.md`, `global_enemy_ai.md` and
  `global_hazards.md`. This widens phase 1's "`global.md` is the home of shared components" to the four `global*.md` files.
- They are split **first**, word for word, and cleaned subject by subject afterwards. The research had proposed the opposite order.
- `PROJECT.md` loses *Conventions* and its boss descriptions and is a map of the code.
- `docs/assault-spawning-scoring-internals.md` is deleted after its useful part has moved (owner). `docs/BULLET_POOL.md` keeps its path.
- Level 1's own facts wait under *Level 1* in `assault_levels.md` for the page `docs/game/missions/edelia.md`.

**Weapon families**
- `ROUNDS.md` (beside `enemy_bullet`) and `ROCKETS.md` (beside `enemy_rockets`) are written in this phase, on the general page shape (owner).

**Records**
- Source is commit `01e09660`. `check_move.py` lists every old sentence and table row that is in no living document; only those need a row in
  `docs/plans/cmy7e55mf00izo32xr8unk4rf/migration/<task key>.md`, with the fate `merged`, `duplicate`, `wrong` or `history`.
- A row goes into the record of the task that made the change, also when the text belongs to another task. It covers gone sentences of its own
  paragraph, list item or table only; a row in another task's record covers only the sentence it quotes. Its home is the beginning of a heading or bold opening that exists.
- Each record ends with `## Dropped`, `## Corrected` and `## Not confirmed`; the closing report is written from them.
- *Player ship*, *Autoloads* and *Ship menu* are in no task's area: the weapon-loadout epic may change them meanwhile.

**Weapons** (owner, 2026-12-28: "For now let's write the truth on how it works now. In one of the next epics all weapons will be reworked";
the pages are adapted then)
- Pages state what each weapon does today, as a fact, without an *Undecided* line. No weapon is repaired in this phase.
- `docs/game/systems/projectiles.md` is the home of what each player weapon hits; values of enemy rounds and rockets are in `ROUNDS.md` and `ROCKETS.md`.
- The rework finds its input in `docs/discrepancies.md`, section *Waiting for the weapon rework*, and in the list of places that describe a weapon, in
  this phase's *as built* section.
- The Mining Laser today: the first **solid** body in its line decides. An ordinary ship or an asteroid stops it and is not hurt; behind a fixed
  structure, the Heavy Gunship or a Ram Corvette without plates everything on the line is burned. The hulls of the Carrier and the two bosses are not
  solid and do not count: their open parts are burned, an ordinary ship behind them stops the beam unhurt.

**The game may be wrong elsewhere**
- No behaviour changes. Pages state what happens now; about 15 points become rows under *Undecided* in `docs/discrepancies.md`.

**Deferred**
- Any change to a weapon: the epic that reworks all weapons, which also adapts the pages.
- Player and game-wide system pages; converting `ENEMY.md`, `HAZARD.md`, `STRUCTURE.md` and `RACER.md` files and replacing their repeated
  rules by links to the system pages; mission pages; the roster's *First-pass roster* heading; splitting `tests/README.md`; stale code
  comments that no discrepancy row named when this phase began.

## Phase 3 - as built (2026-12-29)

Full report: `docs/epics-done/cmy7e55mf00izo32xr8unk4rf/REPORT.md`. Records of moved text: `docs/plans/cmy7e55mf00izo32xr8unk4rf/migration/` (23 records,
1,718 rows), checked by `check_move.py all` beside them. Lookups: `docs/plans/cmy7e55mf00izo32xr8unk4rf/lookup/`.

**Built**
- Sixteen pages in `docs/game/systems/`, each with exactly one row under *Gameplay systems* of `docs/game-reference.md` (checked by `test_docs_integrity.gd`,
  29 tests): `health_and_armour`, `projectiles`, `attack_warnings`, `hazards`, `wrecks_and_cover`, `jamming_and_emp`, `destructible_parts`, `boss_phases`,
  `squads`, `enemy_behaviour`, `waves_and_layouts`, `enemy_routes`, `skill_challenges`, `difficulty`, `encounters`, `race`.
- `assault.md` → `assault.md`, `assault_levels.md`, `assault_routes.md`; `global.md` → `global.md`, `global_combat.md`, `global_enemy_ai.md`,
  `global_hazards.md`. `open_space.md` keeps its path and has a contents line and short hub headings (*Patrols*, *Placed sites*, *Adding something to the hub*).
- New `assault/scenes/projectiles/enemy_bullet/ROUNDS.md` and `assault/scenes/projectiles/enemy_rockets/ROCKETS.md`; `docs/BULLET_POOL.md` at 9 KB;
  `PROJECT.md` at 9 KB with no *Conventions*; `docs/assault-spawning-scoring-internals.md` deleted.
- Closing lookup: 68 questions from the old text, four fresh readers: 66 found, 1 partly, 1 missed. 75 rules checked against the code: 72 confirmed,
  2 partly, 1 wrong; all corrected.
- Sizes (characters, before → after): `assault.md` 172K → 50K (+ 52K + 15K), `global.md` 196K → 60K (+ 48K + 55K + 31K), `open_space.md` 94K → 81K,
  `PROJECT.md` 60K → 9K, `BULLET_POOL.md` 20K → 9K, `enemy-roster.md` 77K → 68K.

**Deviations from the plan**
- Module documents were split first, word for word, then cleaned (the research had proposed the opposite). `global.md` is no longer the single home of shared
  components: the four `global*.md` files are.
- Weapons are described as they work now, with no *Undecided* line (owner, 2026-12-28); their odd points are three rows under *Waiting for the weapon rework*.
- Lookup questions were answered by two readers per round instead of one.
- Level 1's own facts wait under *Level 1* in `assault_levels.md` for `docs/game/missions/edelia.md`.

**What later phases must know**
- A fact is in one place: a rule of play on a system page, the code in a module page, the values and traps of one element in its document. A page names
  a shared rule by link, not by copy; `docs/standards/documentation.md` has the borders (who can hit whom only on `projectiles`; light colours only on
  `attack_warnings`; difficulty factors only on `difficulty`; leash and respawn only on `encounters`).
- `check_move.py` and `pointers.py` are in the plan folder; they are not part of the gate. `check_migration.py coverage` (phase 2) must stay `ok`.
- A new reader finds a fact when the element document links to the page: the miss of the lookup was a fact on the module page that the element document did not link.

**For the weapon rework** (the epic that reworks all weapons starts here)
- Rows: `docs/discrepancies.md` → *Waiting for the weapon rework* (the Mining Laser's stop, `damage_multiplier`, the Standard gun's spread).
- Pages that describe what a weapon does today: `projectiles.md` (*Who can hit whom*, *What can be shot down*, *Piercing*, *The Mining Laser*, *Stats*, *Traps*);
  `health_and_armour.md` (*Damage types*, *Deflection and breakable plates*, *Enemy shields*, *What goes past a shield*); `destructible_parts.md` (*What reaches
  a part*); `wrecks_and_cover.md` (*What each kind of cover blocks*, *Wrecks*); `jamming_and_emp.md` (*Three ways to lose your tools*, *Hijacked rockets*, *Stats*);
  `global_combat.md` (*Armour*, *ProjectileLifetime*); `global_hazards.md` (*Lock tells*, *Seeking ordnance*, *Projectiles in fields*); `assault.md` (*Player
  ship*, *Projectiles & bullet pool*); `global.md` (*Autoloads*, *Ship menu*, *Pickups*); `open_space.md` (3.1, 3.2); `docs/enemy-roster.md` (Ram Corvette, Ally
  Fighter); `docs/game-reference.md` (*Main weapons*, *Sub-weapons*); `docs/game-structure.md` (*Persistence*); `tests/README.md` (*The weapon-mode unlock
  gate*, *Loadout in tests*); element documents `ram_corvette`, `heavy_gunship`, `dreadnought`, `space_fortress`, `twin_laser_drone`, `jamming_structure` (ENEMY.md),
  `big_asteroid` and `wreck` (HAZARD.md). The full list is in the report.

**For the next phase (element documents)**
- Convert `ENEMY.md`, `HAZARD.md`, `STRUCTURE.md`, `RACER.md` and replace repeated rules by links: *Difficulty* sections (16 files) → `difficulty.md`; route sections
  (15) → `enemy_routes.md`; *Squad reactions* (9) → `squads.md`; hub sections (13) → `encounters.md`; armour and parts of the four heavy ships →
  `health_and_armour.md`, `destructible_parts.md`, `boss_phases.md`; the six `RACER.md` files → `race.md`; state-light parts of about 25 files → `attack_warnings.md`.
  33 element documents still name `docs/plans/` or `docs/epics-done/` in *Build state* blocks; remove them.
- Wrong facts in element documents wait as rows under *The document is wrong* (Fang, Isac, Booster Gold, Bogomol, Space Fortress `spin_rate`, route action classes).
  The 30 rows under *Undecided* are for the owner; no page was changed to settle them.
- Player and game-wide systems (overheat, dash, flight and boost, aiming and camera, weapon modes, loadout, ship modules, saves, pickups, mission select, dialog,
  menus and HUD, Infiltration) still have no pages; `docs/game-reference.md` has no row for `BULLET_POOL.md`, the hub recipe or the level tools guide.

**Gaps left**
- Nothing was played. The truth check proved 75 rules in the code; one in 25 was wrong, so some wrong sentences probably remain.
- The long module pages (`assault_levels.md`, `global_combat.md`, `open_space.md`, `tests/README.md`) have contents lines but no line numbers; readers page through them.
- No reason was found for the rule "never remove a hub enemy by camera, screen or distance"; it is stated as a rule only.

## Phase 4 - Combat content documents: every enemy, boss, hazard, structure, racer and enemy weapon on the standards, linking to the shared rules (2026-12-29)

Plan: `docs/plans/cmy8mfnbl01czo32xx4s3sexz/3-plan.md`; context, research and four audits (`audit/`) beside it. Decisions marked (owner) are
defaults the owner can still change when approving the plan.

**Pages and shapes**
- All 49 `.md` files under `assault/scenes/` are converted in place, paths unchanged, on `documentation.md` §3. Templates: `enemy.md`;
  `boss.md` for the Space Fortress, the Dreadnought, the Carrier and the Heavy Gunship (the last two stay under *Enemy ships* in the
  index) (owner); `structure_hazard.md`; and four new ones: `racer.md`, `race_track_piece.md`, `ally.md`, `enemy_weapon_family.md`.
- `boss.md` becomes a complete skeleton that contains the enemy gate's checklist and verb; a test checks it like the enemy template.
- The enemy gate's headings lose their history (owner): `## Design checklist` and `## First-pass roster` (`test_enemy_docs.gd` changes with them).
  `## Variants` stays.
- New pages: `assault/scenes/allies/ally_fighter/ALLY.md`; `assault/scenes/projectiles/enemy_ordnance/BOMBS.md` (gravity bomb, pursuit bomb,
  energy torpedo: in the code the torpedo is a pursuit bomb); the finish line, the track obstacle and the **track mine** as sections of
  `RACE_HAZARDS.md` (the mine's values move there from Bogomol's page). `mines/MINES.md` stays a child page.
- `RACE_HAZARDS.md` is one `##` block per piece (Design, Stats, Implementation inside it); index rows link the piece's heading. A piece may
  carry its own status line when its note differs (the track obstacle: `Implemented — placed nowhere`).
- An enemy weapon with exactly one firer is a section of the firer's page: the hijack pulse is `### The Hijack Pulse` in
  `hacker_frigate/ENEMY.md` (owner); `documentation.md` §2 says so. Turret mounts stay on `defense_turret/ENEMY.md`; no mount family page.
- `ROCKETS.md` is retitled to name no single launcher (owner); `ROUNDS.md` only gets its border checked.

**Borders** (adding to phase 3's)
- A shared rule is one sentence in the element's words plus a link; the element keeps its own values, actions, traps and tests.
- Points are never in an element's Stats (only `scoring.md`); `threat_cost` and the hazard and wreck profile fields are.
- A value of one element on a system page moves to the element page and the system page links it (Hacker warning and lock, Swarm warning,
  Ram plates, Support Ship repair, shield and regen). Comparison tables whose point is the comparison stay on system pages.
- The hub's positions and patrols stay in `open_space.md`; element pages link them.
- The roster keeps the overview, the gated tables, the spawning guide (builders, examples, level-author fields) and comparison tables; it loses
  what retells an element page.

**Truth and discrepancies**
- The nine rows about these pages are resolved (racers, `spin_rate`, route action classes, the `cruise_factor` comment). Code comments that
  change: `race_participant.gd` (`cruise_factor`) and the header of `isac_prowl_state.gd` (owner), nothing else.
- *Undecided* rows stay open and the pages carry `> **Undecided:**` lines (racers' 10 shield charges among them).
- The owner's 2026-12-28 weapons decision applies to **every** weapon, the enemies' included (rounds, rockets, bombs, mines, beams, the hijack
  pulse, turret mounts), as the phase scope and `docs/discrepancies.md` state it (owner): pages state today's behaviour with no *Undecided*
  line, and a new odd point goes under *Waiting for the weapon rework*. Rows already under *Undecided* stay there.
- The bosses' let-go rule on `encounters.md` is corrected in place (the Dreadnought waits `lose_seconds` and has a `hunt_leash_radius`);
  the other bosses' values stay on their pages.
- The bombs page states from the code: the Bomber drops the gravity and pursuit bombs (and lays mines); only the Dreadnought's torpedo tube
  fires the energy torpedo; only the gravity bomb and the torpedo blink a warning.

**The gate** (`tests/integration/test_docs_integrity.gd`, file reads only, no allow-lists)
- `_element_doc_messages()` checks a page under `assault/scenes/`: status line first and valid, `**Concepts:**`, `## Design` → `## Stats` →
  `## Implementation` in order (`RACE_HAZARDS.md`: per piece, as `###`), no `docs/plans/` / `docs/epics-done/` / `docs/ideas/` / *Build state*,
  no history in headings (`§`, `IDEAS`, `Phase <n>`, task keys, `R<n>.<n>`), no `IDEAS §`, `epic §`, `plan §`, `Phase <n> t<n>` in the text.
  During the phase it applies to every page that has a `**Status:**` line; at the end the status line is compulsory for every page there.
- Index rows that link a heading compare their status with the page too. `_combat_row_messages()`: every row of the nine combat sections
  links a page (no `not documented yet`, no module page); asserted on the real index at the end of the phase.
- Later phases that add element pages elsewhere (player weapons, pickups, upgrades) can reuse `_element_doc_messages()` for their folders.

**How the phase runs**
- The tasks run strictly one at a time (`dependsOn` chain), because they share the index, `docs/discrepancies.md`, system pages and records,
  and the record check compares with `HEAD`. A run that cannot finish leaves its record and notes and the next continues.

**Records**
- Source commit `3d46c7df`. `docs/plans/cmy8mfnbl01czo32xx4s3sexz/check_move.py` (phase 3's script, this phase's pages) and records in
  `migration/<task>.md`, same format, fates and closing lists as phase 3. `rehome.py` rewrites the *Home* cells of phase 2 and 3 records when a
  heading changes; those checks (`check_migration.py coverage`, phase 3 `check_move.py all`) stay ok. Rows for phase 3 sentences that survived
  only word for word in `RACE_HAZARDS.md` and the roster go into phase 3's `t22.md`, `t18.md`, `t9.md`.

**Deferred to later phases**
- Player weapons, ship modules, upgrades, pickups, missions, interactables, lore logs, player characters, Infiltration and their templates.
- A turret-mount family page; a separate hijack pulse page; the hub map's positions; splitting module pages or `tests/README.md`.
- Settling any *Undecided* row; stale code comments that no discrepancy row names (for example "(Phase 15 t10)" in `ally_fighter.gd`).
