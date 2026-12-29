# Combat and level systems: one page per shared rule, and the module documents reduced to code — PRD

Phase 3 of the idea *Project Documentation & Development Standards Overhaul* (`docs/ideas/cmy68ho4g00wxqs2ygi46oxq3/`). The original idea text is
kept there, with the decisions of phases 1 and 2 in `DECISIONS.md`.

## The ask

**The epic's description**

> Enemy, boss, hazard and racer documents should link to shared rules such as armour, jamming or squad behaviour instead of repeating them. Today those
> rules sit between code details in assault.md (171K characters), global.md (194K), open_space.md (93K) and 25 long bullets in PROJECT.md, often under
> headings that name an old project phase. This phase gives each shared combat and level system its own page under docs/game/systems/, with the rules of
> play first, then the values, then a short implementation part that links to the code description. The matching parts of the module documents keep only
> how the code works, lose their duplicates and phase history, and are split where that makes them easier to use. PROJECT.md loses its 25 system bullets
> and becomes a short map of the code again. The earlier outline put all 25 or so remaining system pages into one phase. It is now split, because writing
> them all, checking them against the code and taking five large documents apart is too much for one epic. The combat half comes first: all 25 bullets
> belong to it, and the enemy, hazard and racer documents of the next phase need these pages. The player and game-wide half comes later, also because the
> weapon-loadout work is unfinished: the game does not read the saved loadout yet. Phase 2 showed that a fact can be kept and still not be found, as only 9
> of 20 sampled facts were found at the first try, so this phase ends with a lookup by a fresh reader. No game behaviour, scene, resource or art changes.

**Scope of the phase** (from the epic): system pages for the 13 rows of the game reference (health, armour and shields; hazards; wrecks and cover; ability
jamming and EMP; destructible parts; boss phases and reinforcements; squads and messages; encounters; difficulty; waves and level layouts; enemy routes;
skill challenges; the shared rules of the race); a place for the shared combat rules that had no row (general enemy behaviour, shared projectile rules);
the rules of play taken out of `assault.md`, `global.md` and `open_space.md`, the 25 bullets of `PROJECT.md` moved to their homes, `BULLET_POOL.md`, the
internals page and the shared parts of `enemy-roster.md` settled; the discrepancy rows about them resolved; the index, `docs/README.md`, the writing rules
and the rule files updated, a record of where moved text went, a cheap gate check for the index rows, and a closing lookup by a fresh reader.

**The tasks (titles)**

1. A rule page that is missing from the game reference stops the delivery
2. The Assault page is three files with plain names, and the hub section has headings a reader can use
3. The page about shared code is four files: combat, enemy AI, hazards and the rest
4. One page tells who can hit whom and what can be shot down, and enemy rounds and rockets have their own pages
5. The bullet pool page describes the pool as it works today, at about half the length
6. One page explains what happens when a ship is hit: hull, shields, armour, plates and contact
7. One page explains the warning lights and signs of an attack, and mines are described only in their own documents
8. Beams, turrets, fences, twin drones and the Laser Tender are described only in their own documents
9. One page explains hazards and how enemies avoid them
10. One page explains wrecks and what each kind of cover blocks
11. One page explains jamming, EMP and hijacked rockets
12. One page explains how large enemies are taken apart piece by piece
13. One page explains boss phases, reinforcements, the ram and the exhaust wake
14. One page explains when enemies notice the player, how long they fight and when they leave
15. One page explains how groups share roles and tell each other what happened
16. One page explains how a mission runs: stretches, waves, events and how it ends
17. The guide to drawing, checking and previewing a level can be followed without knowing its history
18. Skill challenges have their own page, and the old spawning and scoring internals page is gone
19. One page explains how enemies fly drawn paths and attack at marked points
20. One page explains what the difficulty setting changes and what it never changes
21. One page explains the groups of the hub: who patrols, who comes for the player, and when they give up
22. The hub's map and the recipe for adding something to it are short and up to date
23. One page explains the race: speed, boost pads, brakes, hazards and how it ends
24. The project map is a short map again, and every entry point leads to the new pages
25. A fresh reader finds the facts and confirms the rules, and the epic closes with a report (this task)

**The owner's note on the plan** (*Plan review*, CHANGES_REQUESTED):

> For now let's write the truth on how it works now. In one of the next epics all weapons will be reworked, so text will be adapter to match future state then.

## Player-facing goal

None: no game behaviour, scene, resource value or art changes. The goal is for the next person or session to find a rule of play on one page, in
plain words, and to find how the code does it on a module page that holds only code.

## Scope

**In scope:** the 16 pages in `docs/game/systems/` (13 index rows plus `projectiles`, `attack_warnings`, `enemy_behaviour`, which got new rows), the split of
`assault.md` and `global.md`, `ROUNDS.md` and `ROCKETS.md`, a short `BULLET_POOL.md`, `PROJECT.md` as a map, the record of moved text, one gate check, the
closing lookup.

**Out of scope, and where it goes:** the player and game-wide systems (overheat, dash, flight and boost, aiming and camera, weapon modes, loadout, ship
modules, saves, pickups, mission select, dialog, menus and HUD, Infiltration) and the conversion of the `ENEMY.md`, `HAZARD.md`, `STRUCTURE.md` and
`RACER.md` files go to later phases. A weapon is not repaired; a later epic reworks all weapons (owner). Where the game may be wrong, a row in
`docs/discrepancies.md` and no change.

**Split:** the outline's "all 25 or so system pages in one phase" was split into this combat and level half and a later player and game-wide half.

## Constraints

- The code is the source of truth; nothing is invented; an open intention is marked *Undecided* (weapons excepted, by the owner's note).
- No scene, resource value or art is edited; only comments in the places the plan named.
- Gate time: the test suite was at about 222 of 240 seconds, so the one added check reads a single folder and a table already parsed.
- Phase 1's writing rules and system template; phase 2's short `CLAUDE.md`, rule files and coding standards.
- `check_move.py` (every old sentence has a living home or a row with a reason) and `check_migration.py coverage` (phase 2's records) must stay green.

## Open questions at the time

| Question | Resolved |
|---|---|
| Split the module documents first or last? | First, word for word, then cleaned subject by subject (see the plan, section 1.3). |
| One page per row or fewer, larger pages? | 16 pages, none merged. |
| What happens to the internals page? | Its code description moved to `assault_levels.md`, the rest to `scoring.md` and `skill_challenges.md`; the file is deleted (owner). |
| The Mining Laser: what does it hit? | The first solid body decides and is not burned itself; recorded as a row for the weapon rework (owner, 2026-12-28). |
| How are weapons described? | As they work today, with no *Undecided* line; odd points wait in *Waiting for the weapon rework* in `docs/discrepancies.md` (owner). |
| Does a fresh reader find the facts? | Two rounds; the numbers are in `REPORT.md`. |
