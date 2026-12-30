# Research: one page per shared rule, module documents reduced to code

Facts about the project: [1-context.md](1-context.md) and the audits beside it. This page says what the scope looks like now, what others learned,
which ways there are, and what the plan has to decide.

## 1. Scope check

The scope was compared with the code, `DECISIONS.md` and both reports. **It holds.** These points change or need a word:

| Scope says | Found | Proposal |
|---|---|---|
| 13 rows of the game reference get pages | true; all 13 link into module documents, `PROJECT.md`, the wreck page or the internals file | 13 pages |
| general enemy behaviour and projectile rules have no row | true. Attack warnings are a third subject of their own: about 25 `ENEMY.md` files need exactly that link | 3 pages and 3 new rows: `projectiles`, `attack_warnings`, `enemy_behaviour`. **16 pages in all** |
| the wreck row links to an element's page | the element page has values and pieces; what cover blocks for whom is a shared rule told in four places | `wrecks_and_cover` owns the rules, `wreck/HAZARD.md` keeps the values |
| the discrepancy about code comments with "grandparent" | the row misses `defense_turret.gd`. In level 1 and the hub the container comes from a group. In the race, whose container is in no group, the pool really falls back to its grandparent | correct the wording, but keep the instruction: a pool stays a direct child of the ship's root |
| one count in `global.md` is wrong (10 configs, 25 in code) | true (27 with two test fixtures) | write no count: "every entity config" |
| facts about weapon families go to their existing document | rounds and rockets have none. The writing rules plan `ROUNDS.md` and `ROCKETS.md` for later. The rocket text in `assault.md` is one paragraph of 5,300 characters | question 3 in section 6 |
| the internals file is settled | about 8,000 of its 22,400 characters are a useful code description, the rest is a duplicate or history. Four open owner questions quote it | split it, delete it, reword the four rows so the questions stay open |
| level 1's own facts | about 9,500 characters are facts of one mission, whose page (`docs/game/missions/edelia.md`) belongs to a later phase | keep them together under one heading *Level 1*, ready to be lifted out |

Phases 1 and 2 did no part of this work. Their gap that belongs here: phase 2 moved text **into** `assault.md`, `global.md` and `open_space.md`, so these are
larger than when this idea started.

## 2. What others learned

| Finding | Tradeoff | Typical values | Source |
|---|---|---|---|
| **Readers arrive at a page, not at a book.** A topic should work alone, have one limited purpose, say where it belongs, follow a type, and link richly. Tables of contents do not scale | a page that works alone repeats a sentence of context. Too many tiny pages move the effort into following links | one purpose per page | [Every Page is Page One](https://everypageispageone.com/the-book/) |
| **People follow a link when its words promise the answer** ("information scent"). The same title is strong for one question and weak for another | plain names ("What blocks a shot") are longer than class names, and developers do search for class names. So: plain title, class name in the first lines or in the *Implementation* part | - | [Nielsen Norman Group](https://www.nngroup.com/articles/information-scent/) |
| **Reference text describes and does nothing else, and follows the structure of the thing it describes.** Rules, instructions and reasons belong elsewhere and are linked | splitting rule from code puts two places in reach of one change. A player rule therefore needs its own home, not a copy | - | [Diátaxis, Reference](https://diataxis.fr/reference/) |
| **Improve in small finished steps, not by a tear-down.** Do not build empty structures first | small steps leave a mixed state for a while: some rules moved, some not. Each step must take the old text away in the same change | one page, one paragraph at a time | [Diátaxis, how to work](https://diataxis.fr/how-to-use-diataxis/) |
| **Accept some repetition, but not in parallel sources.** Each source needs a clear, separate scope. Wrong text is worse than missing text | a link instead of a copy costs the reader one step; a copy costs every later change | - | [Write the Docs](https://www.writethedocs.org/guide/writing/docs-principles/), [Google](https://google.github.io/styleguide/docguide/best_practices.html) |
| **When migrating, leave behind what is only old, and delete what is certainly wrong** | Google's advice is to delete when in doubt. This project's rule is stronger ("do not remove useful information"), so here a dropped sentence needs a recorded reason | - | [Google](https://google.github.io/styleguide/docguide/best_practices.html) |
| **A page read by an AI agent:** a contents list on top when it is longer than 100 lines, because the agent may read only its beginning; references one link deep from the entry page | a contents list has to be kept up. One link deep is not reachable here (entry page → index → page), so the index row must be the last hop, not the module page | contents above 100 lines; split near 500 lines (their number for skills) | [Claude, skill authoring](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices) |
| **File names, folders and sizes are signals** an agent uses to choose what to load | flat names (`global_hazards.md`) say more in a listing than `hazards.md` in a deep folder, and are uglier | - | [Anthropic, context engineering](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents) |
| **Game teams read small design pages, not a hundred-page document; but a wiki turns to chaos without somebody tidying, and drafts must be kept apart from published rules** | many pages need an index that is checked, and open points must be visible as open | - | [Game Developer](https://www.gamedeveloper.com/design/learning-the-ways-of-the-game-development-wiki) |

No source was found that measured finding facts after a split of large project documents. Whether the split helps can only be tested here, with the lookup.
The one-page-design talk (GDC 2010) could not be read, only its download page, and is not used.

## 3. The Mining Laser today (decided by the owner)

**The Mining Laser does no damage to an ordinary enemy ship that it hits first.** One audit concluded it from the code, and a throwaway script confirmed it in the engine: one second of
fire at a ship straight ahead, standing still. Settings: the weapon's own `beam_dps` of 30.

| Target | Hull before → after |
|---|---|
| Fighter, Sniper, Bomber, Swarm Drone, Razor Drone, Missile Corvette, Mine Layer, Support Ship | no change |
| Ram Corvette with its plates | no change (its armour refuses the beam by design) |
| Defense Turret | 90 → 39 |
| Heavy Gunship | 700 → 649 |

Cause: `beam_behavior.gd` ends the beam at the first solid body and leaves that body out of the targets. Things that answer `is_laser_blocking()` with
false are burned: fixed structures, the exposed Ram and the Heavy Gunship. The beam passes through them, so an ordinary ship **behind** one is burned too
(measured by the plan review: a Fighter behind a Defense Turret fell from 60 to 9). The hulls of the Carrier, the Space Fortress and the Dreadnought are not solid
(`collision_layer = 0`): the beam burns their open parts and goes on, and an ordinary ship behind them stops it and is **not** hurt (measured: 60 → 60). What counts
is the first solid body in the line.
No test fires it at a plain ship. It is the cause behind the row about
asteroids in `docs/discrepancies.md`. It also leaves Final Resort and the damage pickup nearly without effect, because this is the only weapon they strengthen.

**Owner, 2026-12-28:** "For now let's write the truth on how it works now. In one of the next epics all weapons will be reworked". So this phase changes no behaviour, the pages
state the fact without an undecided mark, and the point waits in `docs/discrepancies.md` in a list for the weapon rework.

## 4. Other contradictions found

About 23 places where a document is wrong and 17 where the game may be. The full lists, with proof, are in
[audit/combat.md, section 3](audit/combat.md#3-contradictions-found-verified-in-code-not-in-discrepanciesmd) and
[audit/level.md, section 3](audit/level.md#3-contradictions-not-yet-in-discrepanciesmd). The ones that change what a page may say:

**The document is wrong** (correct while the text moves):
- Mission difficulty is not only what the layout contains: the Space Fortress, the turret pair and the jamming towers take the chosen level too.
- The table of difficulty factors stands in no document, only in `enemy_difficulty.gd`.
- `BULLET_POOL.md` says a dead ship's shots finish their flight. They vanish, except ordnance that is meant to stay.
- "Any player hit defuses it" is wrong for the energy torpedo and for chain mines.
- Nine more enemies than the Bonus Drone cost nothing when they leave.
- The roster's hazard table lacks six ships.

**The game may be wrong** (rows for the owner, "undecided" on the page; everything here comes from reading the code):
- A skill challenge runs on while the game is paused, so a pause earns the clean bonus.
- Level 1: a wave at 3.5 s is listed before waves at 2.0 and 3.0 s, so three groups appear at once, unlike what the editor shows.
- The Space Fortress disappears after 240 s and the mission goes on.
- After "FINISH!" the race has no way back. Dying in it may leave the game paused.
- A hub patrol that has not noticed you does not react to being shot from out of its sight.
- Damage reduction also spares temporary health. Shields return although the hull is still being hit.
- EMP Blast makes the Power Source impossible to hit for as long as it lasts. (Not the Bonus Drone, as this page said before the plan review: in a mission it flies a route,
  and a ship on a route stops and can be shot.) The Ram Corvette is immune to EMP Blast but not to EMP zones.
- Allied fighters take no damage from hazard fields, exploding wrecks or placed mines.

## 5. Ways to do it

### A. How the pages are cut

| Way | For | Against |
|---|---|---|
| **A1. 16 pages: one per index row, plus three** (proposed) | the index row is the title a reader looks for; pages of about the size of `scoring.md` | reinforcements, ram and exhaust trail share the bosses' page and need clear headings there |
| A2. fewer, larger pages (combat, levels) | fewer links | repeats today's problem: a fact under a heading nobody would open |
| A3. one page per component (25 or more) | matches the code | several pages for one player question |

Pages: `health_and_armour`, `projectiles`, `attack_warnings`, `hazards`, `wrecks_and_cover`, `jamming_and_emp`, `destructible_parts`, `boss_phases`, `squads`,
`enemy_behaviour`, `waves_and_layouts`, `enemy_routes`, `skill_challenges`, `difficulty`, `encounters`, `race`. The reason for each is in section 0 of the
audits. Two borders to fix in the plan: the hit table (who can hit whom) stands only on `projectiles`; the difficulty numbers of encounters stand only on `encounters`.

**Values.** A system page's *Stats* holds only what the shared part owns (0.5 s after a hit without damage, the 0.25 s floor for warnings, the colours). The audits list
values of single enemies as proof. They are not to be copied: link to the `ENEMY.md`. Comparison tables are allowed where comparing is the point, such as the boss ladders and shield table.

### B. How the module documents are split

| Way | For | Against |
|---|---|---|
| B1. keep three files, only shorter | no link changes | `global.md` would still be over 130,000 characters |
| **B2. flat files beside them** (proposed) | the name says the content; `docs/architecture` stays where it is, as decided; few links with a heading exist (81 into the three) | whole-page links and 99 plain pointers must be checked with the script |
| B3. a README beside each code folder | nearest to the code | breaks "global.md is the home of shared components", and spreads code text over folders without an index |

Proposed files, with sizes from the audits' section maps. "After" is an estimate and no target to cut towards:

| File | Holds | This text today | After, about |
|---|---|---:|---:|
| `assault_levels.md` | spawning, clock, director, layouts, masks, lint, budget, dock, *Level 1*, the useful part of the internals | 54,000 | 38,000 |
| `assault_routes.md` | route data, follower, actions, route spawning | 22,000 | 12,000 |
| `assault.md` | keeps: map, player, projectiles, hazards, race, HUD | 104,000 | 45,000-60,000, as most element text repeats `ENEMY.md` files |
| `global_combat.md` | health, hit boxes, armour, shields, parts, contact, projectile lifetime, boss parts | 47,000 | 30,000 |
| `global_enemy_ai.md` | brain and mover, idle, squads, messages, state light, attack controller, difficulty | 63,000 | 40,000 |
| `global_hazards.md` | hazards, EMP, ability lock, seeking ordnance | 28,000 | 18,000 |
| `global.md` | keeps: map, autoloads, menus, ship modules, pickups | 58,000 | 58,000 |
| `open_space.md` | stays one file; section 3.3 gets plain headings: patrols, places, encounter director, adding something | 94,000 | 75,000 |

`BULLET_POOL.md` keeps its path and becomes about half as long. The roster keeps its path; its rules of play move out.
Splitting `global.md` has one more use: the part the open loadout tasks edit stays untouched.

### C. How nothing gets lost

| Way | For | Against |
|---|---|---|
| C1. a row per passage, as in phase 2 | proven | phase 2 needed about 570 rows for 118,000 characters. This phase touches about four times as much, most of it only moved |
| **C2. a script finds what disappeared, and only that needs a row** (proposed) | the effort goes where text was reworded or dropped | it proves presence, not a good place |
| C3. read the diff | cheap | nobody can see a missing sentence in a diff of 200,000 characters |

`vanished.py` does C2. Tried on phase 2's work it reports 16 of 978 sentences of `assault.md` and 94 of 449 of `PROJECT.md` as changed or gone; on an
unchanged file it reports none. It does not notice a new line break, bold text or a new link target. A record then holds: the sentence's first words, its fate (`merged`, `duplicate`, `history`, `wrong`), and where it is now.
It cannot see that a reworded rule has changed its meaning. That needs the code proof and a second reader.

### D. The order of work

Proposed: **one system at a time, from the code to the finished state.** One task writes the page, checks it, takes the rules out of the module page and
`PROJECT.md`, changes the index row and records what disappeared. The split into files comes **after** the pages of that file are done.
- Splitting first would move text that is deleted a day later, and would repair links twice.
- Writing all pages first would leave every rule in two places for most of the epic.
- The tasks form a chain, because nearly all touch the same three files. Closely related pages can share a task (skill challenges with waves; destructible parts with boss phases).
- `projectiles`, `health_and_armour` and `attack_warnings` come first: the other pages link to them.

### E. The check in the gate

One function in `test_docs_integrity.gd`: list the `.md` files of `docs/game/systems/` and compare with the rows under *Gameplay systems*. A page without
a row, two rows for one page, and a row that links to a heading of such a page are errors. The last one matters: the check of equal status only works for a link without a heading. Cost: one
folder listing and a table that is already read. A check of plain pointers was considered and is not proposed for the gate: the pointers
have no fixed form (4 false alarms in 99). Turning them into links is better, because links are checked already.

### F. The closing lookup

Phase 2's reader had seen the old text first, and its second round used the same facts. Proposed here:
1. The questions are drawn from the **old** text by one agent: at least two per system page, some asked as a player would, some as a developer would, some
   about traps. About 40.
2. A **second** agent, with no access to the old text or the answers, starts at `CLAUDE.md` and names a page and heading before opening it. Allowed: three steps, no search.
3. Score it, repair the misses, then ask **new** questions in a second round. Repaired facts prove only the repair.

## 6. Decisions for the plan, with a proposal

| # | Question | Proposal | Why |
|---|---|---|---|
| 1 | 16 pages with these ids? | yes | section 5 A |
| 2 | Which files are split off? | the five of section 5 B; all flat in `docs/architecture/modules/` | names show in a listing |
| 3 | Do rounds and rockets get `ROUNDS.md` and `ROCKETS.md` now? | yes, both, holding only the tables and text that lose their place, on the general page shape. Bombs and the torpedo go to the Bomber's and Dreadnought's pages | the text has to leave `assault.md`; any other place would move it twice. It is close to the border of the scope (element documents come later), so the owner should see it |
| 4 | Does the element text in `assault.md` that repeats `ENEMY.md` files get removed? | yes, after comparing; what is missing is added to the `ENEMY.md`, nothing else there is converted | otherwise the module page stays a second copy |
| 5 | The tests' *First-pass roster (IDEAS §36)* heading | leave it | a test pins it, and the enemy phase handles the roster |
| 6 | What happens to rules in `ENEMY.md` files that repeat a system page? | nothing in this phase, except links to moved headings | the next phase converts these files and needs the pages first |
| 7 | A line in `CLAUDE.md` for the system pages? | one row in *Where to look*, and the sizes corrected | today a reader reaches them only through the index; phase 2 allows a line that every session needs |
| 8 | How are the 17 "game may be wrong" cases handled? | one row each in `docs/discrepancies.md`, and an undecided line where a page touches the point. Stale comments that no row in scope names are recorded, not changed | the scope allows comment changes only for named rows |
| 9 | Who repairs the Mining Laser? | nobody in this idea so far: a later epic reworks all weapons (owner) | until then the pages say how it works now |

## 7. What testing can and cannot show

- The gate proves links, headings, index rows, status labels and sizes. After this phase also: no system page without its row.
- The scripts show what disappeared and which plain pointers lead nowhere.
- Nothing proves that a rule is true. Each rule's proof stands in the audits; a second reader should sample each page against the code.
- A comment change in a `.gd` file still runs the whole gate. The documentation test alone takes one second:
  `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/integration/test_docs_integrity.gd -gexit`.
