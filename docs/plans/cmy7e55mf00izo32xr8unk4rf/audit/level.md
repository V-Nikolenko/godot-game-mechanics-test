# Audit: the level half

Research only; nothing was run in Godot. "Verified" means read in the code and in the `.tscn` / `.tres` values. Paths are
relative to the repo root. Short names: **A** = `docs/architecture/modules/assault.md`, **G** = `docs/architecture/modules/global.md`,
**O** = `docs/architecture/modules/open_space.md`, **I** = `docs/assault-spawning-scoring-internals.md`,
**R** = `docs/enemy-roster.md`, **RH** = `assault/scenes/race/track/RACE_HAZARDS.md`, **S** = `docs/game/systems/scoring.md`,
**L1** = `assault/scenes/levels/edelia/1/level_1_layout.tscn`.

## 0. Recommended pages

| Page | Why it is its own page | Index row it serves (`docs/game-reference.md`, *Gameplay systems*) |
|---|---|---|
| `waves_and_layouts.md` | how a mission runs: stretches, waves, events, end conditions | Waves and level layouts |
| `enemy_routes.md` | how one Assault ship behaves: entry, stops, cues, exit | Enemy routes |
| `skill_challenges.md` | short, but it has its own index row and its own class pair. Owns the window rules and values; S keeps one paragraph on the points | Skill challenges |
| `difficulty.md` | crosses both modes; read by enemy pages, levels and the hub | Difficulty |
| `encounters.md` | the hub only | Encounters |
| `race.md` | the race only; RH stays the page of the track pieces | Race |

Six pages, no merge. Merging routes into waves is possible (one author draws both) but routes are
mentioned in 29 enemy and hazard documents and answer another question. Do not make a page for lint or the dock: they are tools, not rules of play.

## 1. Section map

Sizes are characters. "Dup" = where else the same facts stand. Kinds: P play rule, V value, C code recipe, E editor steps,
H history, T test facts, 1 one-element fact.

### assault.md

| Heading / sub-block | Size | Holds | Destination | Dup |
|---|---|---|---|---|
| `Assault Module` (intro) | 1,055 | P overview | stays | `docs/game-structure.md` *Assault Mission* |
| `Directory map` | 4,000 | C, with H in the comments (Ph3, Ph5, Ph7, Ph8, Ph9, Ph12) | stays, markers removed | game-structure *Directory Structure* (short) |
| `Wave / spawn system`: `WaveManager`, `WaveBuilder` bullets | 2,500 | C | layout architecture file (section 7) | I 2.1-2.3 |
| same: "The old path mover is gone" | 520 | H, plus the gate `test_no_rails.gd` | drop as history; keep one line on the gate in `tests/README.md` | R *Quick Rules* |
| same: "Squads from spawns" | 1,300 | C | stays with the spawn code | G *SquadController*, R *Formation Types* |
| same: `BaseEnemy` bullet to the end | 4,350 | C and T: contact damage, hurtbox, sprite, readability sweeps | combat half (other agent); not level text | `tests/README.md` *What a new enemy owes*, G |
| `The level clock (Phase 15 t5)` | 3,450 | C, T, one P ("level lasers hit only the player") | C to the layout architecture file; the seeding duty also in `tests/README.md` | I 2.2 (short) |
| `Enemy routes — the drawn-path data and its math (Phase 15 t2)` | 2,040 | C; P hidden in it: `speed_after`, `ease_legs`, facing | P to `enemy_routes`; C to the routes architecture file | none |
| `Flying a route — AssaultFrame and RouteFollower (Phase 15 t3)`: end rule and EMP bullets | 1,150 | **P** | `enemy_routes` | I 2.4, R *Quick Rules* |
| same: the rest | 1,900 | C | routes architecture file | none |
| `Cues and route actions — RouteActions (Phase 15 t4)`: first 4 bullets | 2,700 | C; P: "a cue is the only way a route ship acts" | P to `enemy_routes`, C to the routes architecture file | R *Assault route actions* |
| same: gun, dash, ordnance, heavy, twin / tender, Carrier bullets | 9,000 | 1, V, T, H | each family's `ENEMY.md` → *Assault: route actions*, after a check that it is not already there; shared helpers (`RouteBurst`, `RouteDash`, `live_spawn`, `cue_tail`) to the routes architecture file | the `ENEMY.md` files; R table of actions |
| `Route spawning — ... (Phase 15 t6)` | 3,040 | C | routes architecture file | I 2.3 |
| `Asteroids, allies and the Bonus Drone on routes (Phase 15 t10)` | 1,840 | 1, C, H | big asteroid `HAZARD.md`, Bonus Drone `ENEMY.md`, ally page (later); `straight_route` to R | R *Movement Types*, I 2.6 |
| `Levels are layouts — how to draw one (Phase 15 close)` | 2,070 | E, "never seen by a person" | first section of the layout architecture file | `.claude/rules/levels.md` links here |
| `Level layouts — ... (Phase 15 t7)` | 4,170 | C, E | layout architecture file | none |
| `Difficulty variants of a layout ... (Phase 16 t10a)`: masks, seeds, mission level | 2,560 | C; P: read once at load | P to `difficulty`; C to the layout architecture file | G *Enemy difficulty* bullet 2 |
| same: "Level 1's variants" table and two paragraphs | 2,670 | 1 (one mission), T | mission page `docs/game/missions/edelia.md` (later); until then a *Level 1* architecture section. Test lists (`LEVEL_1_ADDED`, `LEVEL_1_SWAPPED`) to `tests/README.md` | none |
| `Layout lint — ... (Phase 15 t8)`: rules table, copies, pan box, per difficulty, budget fields | 5,900 | C, V | layout architecture file | PROJECT.md *Conventions*, `.claude/rules/levels.md` |
| same: "L9's pre-reject", "One timeline per route" | 1,170 | C and H (timings) | keep two sentences, drop the timing history | none |
| same: "Known gap", "Not modelled" | 620 | trap | keep, with the lint | *Levels & director* repeats the gap |
| same: Level 1 budget table | 890 | V, H (retired sources) | values with level 1; source column is history | comments of `level_1_budget.tres` |
| `The timeline dock — ... (Phase 15 t9)`: dock, preview | 2,300 | E | layout architecture file | PROJECT.md *Conventions* |
| same: `LayoutTimelineModel`, templates | 3,740 | C, V, T | layout architecture file | none |
| `Scoring` | 1,950 | P, C | reduce to a link: S owns the rules, I the code | S, I 3 (all of it) |
| `Levels & director`: `LevelDirector`, `Level1Director`, five sections | 2,650 | C; P: end conditions | P to `waves_and_layouts`; C to the layout architecture file | I 1, 2.1 |
| same: "Level 1 as a layout" | 2,460 | H (converter), 1 | nearly all history; keep canvas and naming rules, the wave order note | plan `docs/plans/cmxw5vw4t003zpk2xbly13hr3/` |
| same: "§20 patterns", "Hacker Frigate and jamming tower" | 2,620 | 1 (one mission) | mission page (later) or a Level 1 section | none |
| same: "Level 1's gates since t20b" | 1,770 | T, H | `tests/README.md`; drop retired names | *Layout lint* |
| same: "The climax" | 1,340 | 1, P, C | mission page; end rule to `waves_and_layouts` | none |
| same: static children (`LogRecord`) | 1,090 | trap, C | stays with the director; trap line | comment in `level_1.tscn` |
| `Race sub-mode` | 3,470 | P and C mixed | P and V to `race`; C stays | RH (hazard contract, trapped panels, throttle) |
| `GUI` | 1,235 | C, some H | stays | S *What the screen tells you* |
| `Links` | 819 | links | stays | none |

### global.md, `Enemy difficulty: the seam, the maps and the applier (Phase 16 t3)` (16,290)

| Sub-block | Size | Holds | Destination | Dup |
|---|---|---|---|---|
| intro | 480 | P: what never changes | `difficulty` | R *Difficulty* paragraph |
| seam, stamping | 1,480 | C | stays | A *Difficulty variants* |
| maps, applier, `map_issues`, pools | 2,700 | C | stays | `docs/standards/gdscript.md` links here |
| "Tests that write config fields" | 360 | T | `tests/README.md` (already has it) | `tests/README.md` *Difficulty in tests* |
| Gates, registry rules | 1,370 | T, H | `tests/README.md` | same |
| Small craft, Specialists A / B, Heavies, Late-system | 5,460 | 1, V, H | each `ENEMY.md` (most have a table by level); shared rules (busy-time rule) stay | the `ENEMY.md` tables |
| Weapon scenes: rockets and mounts | 1,660 | C, V | stays, or the rocket and mount documents | `enemy_rocket.gd`, `turret_mount.gd` |
| Open Space director | 370 | pointer | `encounters` / `difficulty` | O *Difficulty* |
| roster gate | 1,200 | T | `tests/README.md` *What a new enemy owes* | same |
| last paragraph "EMP on structures, Phase 11 (t12)" | 1,170 | **not difficulty at all**: jamming / EMP | combat half; easy to lose here | hazards text |

The factor table itself (`FACTORS`) is in **no** document. `difficulty.md` must take it from `enemy_difficulty.gd` (section 2.4).

### open_space.md, `3.3 Ambient patrol — ...` (36,900)

| Sub-block | Size | Holds | Destination | Dup |
|---|---|---|---|---|
| `_spawn_patrol()`, group paragraphs (Fighter to Dreadnought) | 7,800 | V (anchors), T (clearances), H (phases) | who / where table to `encounters`; clearance numbers to `tests/README.md` *The hub clearance check*; seed draw rule stays | comments of `sector_hub.gd` |
| Defended derelict site, Tactical space, Heavy ground, jammers, EMP zone | 6,350 | 1 (places in the hub), T | a hub section of O (map of the sector); not encounters | game-structure *Places* |
| bullets on `patrol_seed`, `squad_size`, rings | 2,160 | C | stays | none |
| "Adding something to the hub" and its table | 1,750 | C recipe, trap | stays (short, good) | `tests/README.md` *The hub clearance check* |
| Semantic spawn placement | 1,060 | P and C | P to `encounters` | none |
| Encounters, tethers, group rules | 2,770 | **P** hidden in C | `encounters`, C stays | PROJECT.md *Conventions*, G *AnchorIdle* |
| capture routes | 1,560 | C | stays | code comment |
| Dynamic encounters, combinations, escort bait, reinforcement, `try_spawn`, placement, pacing | 7,100 | P, V, C | `encounters` | R *Random encounters*, *Bait a salvo* |
| Difficulty table | 1,540 | P, V | values to `encounters`; one row in `difficulty` links there | R |
| Not built, Gates, Cleanup and respawn, Salvage, Squad channel, acceptance replay | 4,740 | P (cleanup, respawn, Salvage), T, C | P to `encounters`; T to `tests/README.md`; squad channel to the squads page (combat half) | Salvage Drone `ENEMY.md` |

### assault-spawning-scoring-internals.md: see section 4

### enemy-roster.md (shared parts)

| Heading | Size | Holds | Destination | Dup |
|---|---|---|---|---|
| intro, coordinate note | 1,140 | C | stays | A |
| **Threat costs** paragraph (inside `salvage_drone`, a misplaced shared table) | 800 | V | `encounters` links to it, or it gets a heading of its own; `tests/README.md` points to it by name | `threat_cost` in the configs |
| `Roster at a glance` table | 8,600 | index of enemies | stays (a test reads it) | `ENEMY.md` verbs |
| same: "Bait a salvo", "Random encounters", "Difficulty" paragraphs | 2,580 | **P** | bait: Missile Corvette `ENEMY.md`; the others to `encounters` and `difficulty` | O, G |
| `First-pass roster (IDEAS §36)` | 640 | H | drop (dossier) | none |
| `How to Spawn Enemies` 1-4 | 960 | C recipe | stays | A `WaveBuilder` |
| `Non-Enemy Spawns` | 640 | C, 1 | stays | none |
| `Movement Types` | 370 | V (angles; verified against `straight_route()`) | stays | none |
| `Formation Types` | 2,270 | C, V (defaults verified against `wave_builder.gd`) | stays; "a formation is a spawn layout, not a behaviour" also in `waves_and_layouts` | A *Wave / spawn system* |
| `Quick Rules` | 2,270 | mixed P, C, combat | route rows to `enemy_routes`; "DURATION-only" rows to `waves_and_layouts` author rules; rockets / supports to combat | A |
| `Assault route actions (Phase 15)` | 1,100 | table of actions | stays or moves to `enemy_routes` *Interactions* | A *Cues and route actions* |

### RACE_HAZARDS.md

| Heading | Destination |
|---|---|
| `The hazard contract` | lethal contact is **P** for `race`; the method table stays |
| `RaceWall`, `RaceAsteroid`, `RaceLaser` | stay (this is their shared page) |
| `Trapped panels & player throttle (Phase 2–3 mechanics)` | trapped panel and throttle to `race`; the detail of a pad stays, but the pad has no section of its own: add one |
| `Files` | stays |

## 2. Rules of play, verified in code

### 2.1 `waves_and_layouts`

| Rule | Proof (file, symbol, value) | Text today |
|---|---|---|
| A mission is a fixed list of stretches ("sections") played in order; each has its own background, waves and events | `level_director.gd` `_advance()`; `LevelSection` | A *Levels & director* |
| A stretch ends in one of three ways: after a set time (`DURATION`), as soon as its last wave has been triggered (`WAVES_COMPLETE`), or when everything is gone after the last wave (`ENEMIES_CLEARED`) | `level_section.gd` `EndCondition` | A |
| A timed stretch ends whether or not ships are alive. Ships on screen fly on; waves not yet triggered are lost; ships already due with a delay still arrive | `load_section()` clears `_waves`, keeps `_pending`; the container is not emptied | A clock, I 2.1 |
| In a "clear" stretch the check starts when the last wave triggers. It waits until the enemy container is empty **and** no delayed ship is pending, then 0.2 s more | `_wait_enemies_cleared()`, `_wait_seconds(0.2)` | A clock |
| "Empty" includes enemy rounds, mines and shards, not only ships | the container is `BulletPool.CONTAINER_GROUP`; comment in `_wait_enemies_cleared()` | R *Quick Rules* (mines, rockets) |
| It never waits for ever: after the timeout everything left is removed at once and the mission goes on. Removed ships count as escapes | `enemies_cleared_timeout`; default 10 s; `child.queue_free()` | A mentions only the timeout; **nowhere told as a rule** |
| So the Space Fortress fight has a limit of 240 s, after which the boss vanishes and the mission continues | L1 `StationAssault` `enemies_cleared_timeout` = 240.0; no exit in its brain | Fortress `ENEMY.md` line 4 (number only) |
| Nothing else ends a mission but the last stretch or the player's death. Death pauses the game and shows GAME OVER; continue restarts the mission from the start | `player_fighter.gd` `_on_health_changed()`; `game_over.gd` | game-structure |
| After the last stretch: closing dialog, debrief, results saved, exit cutscene; the first clear leads to Infiltration, a replay to the hub | `level_1_director.gd` `_on_level_complete()`, `LevelExitCutscene.go_to_hub` | S (debrief), game-structure |
| A wave is a group that belongs together for the wave bonus; it is triggered at a time counted from the start of the stretch | `WaveResource.trigger_time`, `WaveManager.advance()` | A, I 2.2 |
| Waves come by the clock, not when the last one is destroyed | same | nowhere said plainly |
| Waves trigger in **list order**: a wave listed after a later one waits for it | `advance()` `break` on the first wave not due | A (one clause), PROJECT.md |
| Members of a wave may arrive a moment apart (`delay`, formation stagger, a "train" of copies, a mirrored twin) | `_spawn_with_delay()`, `_expand_formation()`, `_expand_copies()` | A, I 2.2 |
| A formation decides only where and when ships appear; on routes it keeps its shape as long as the routes run | same | R |
| "Clearing a wave" is a scoring rule only: it opens nothing and speeds nothing up | `_maybe_award_wave_clear()` is the only reader | S owns the bonus: link |
| Events belong to a stretch and run on its clock: laser columns, the laser wall, skill challenges, Bonus Drones | `layout_event.gd` `LayoutEventKind` | A |
| A laser column shows a warning line, charges, burns, and dissolves; it hurts only the player, in one lethal hit | `warn` 3.0, `active` 4.0 (no override in L1); `hit_mask_override = PLAYER_HURTBOX`; `_KILL_DAMAGE` 9999 | A clock (half a line) |
| A spawn appears relative to the camera's **current** view, without shake, so nothing pops in when the player has panned | `spawn_position()`, `AssaultFrame.view_offset()` | A |
| The camera pans at most 100 px sideways and 380 px up or down from the rest view of 1280 × 720 | `arena_camera.gd` `H_LIMIT`, `V_LIMIT` | A *Layout lint* (pan box) |
| Same level, same difficulty, same player movement: same ships on the same ticks | `level_seed`, physics clock, `test_assault_determinism.gd` | A clock |

**Level 1 as built** (from L1; for the future mission page, not for the system page):

| Stretch | End | Waves | Events |
|---|---|---|---|
| `deep_space` | 30 s | 32 (0-29 s) | wall at 0; columns at 6, 14, 22; challenge at 10; Bonus Drone at 15 |
| `asteroid_belt` | 30 s | 7, asteroids only | none |
| `station_assault` | cleared, 240 s limit | 1: the Space Fortress | none |
| `planet_approach` | 110 s | 33 (2-106 s) | columns at 10, 25, 38, 55, 78, 98; Bonus Drones at 40, 90; challenge at 70 |
| `cloud_descent` | cleared, 10 s limit (default) | 24 (0-76 s); starts with 5 Ally Fighters | columns at 8, 18, 34; Bonus Drone at 25 |

Author rules worth stating: `ENEMIES_CLEARED` may hold only what leaves by itself (lint L8); no persistent mine or rocket launcher
there; structures and bosses are the only ships without a route (L7 `own_allowlist`); no EMP and no sector jammer in Assault (L13).

Unclear: whether the boss is meant to disappear at 240 s; whether the closing 10 s limit is meant as a rule or only a safety net
(the code comment calls it a safety net). `WAVES_COMPLETE` is used by no level.

### 2.2 `enemy_routes`

| Rule | Proof | Text today |
|---|---|---|
| In a mission every ship except bosses and fixed structures flies a drawn path; its own AI is off | `RouteFollower._setup()` → `suspend_ai()`; lint L7 | A, R |
| The path is fixed in the world when the ship appears: panning the view does not move it | `_origin` set once in `_setup()` | A |
| It starts outside the view (lint: at least 16 px beyond its hull, wherever the camera has panned) | L2 `edge_margin` 16.0 | A |
| It may stop on the way (a hold), leave the stop at another speed, and ease in and out; default speed 240 px/s | `route_stop.gd` `hold`, `speed_after`; `enemy_route.gd` `speed`, `ease_legs` | A |
| It faces along its path, in a fixed direction, or at the player (turning at 3.0 rad/s) | `RouteFace`; `face_turn_rate` | A |
| It attacks only at marked points ("cues"). A ship with no cue does nothing but fly, and can still ram | `_fire_cues()`; contact armed by `suspend_ai()` | A |
| The point is fixed; the aim is not: it aims at the player when the action fires | per family `*_route_actions.gd` | A (gun, dash bullets), ENEMY files |
| It fires only while its hull centre is in view; a shot due outside is skipped, not postponed | `RouteActions.in_view()` | A |
| A refused cue is skipped, never retried | `_start_cue()` | A |
| A dash or charge ends the path: the ship leaves along the dash line at the dash speed; later cues are dropped | `ends_route`, `_cues_closed`, `finish_route(dir, speed)` | A |
| At the end of the path it is removed if out of view; else it flies on straight, at 120 px/s or faster, until its hull is out of view | `finish_route()`, `_check_exit()`; `min_exit_speed` 120.0 | A, I 2.4, R |
| Leaving alive is an escape for scoring (link to S) | `tree_exited` in `score_tracker.gd` | S |
| The Bonus Drone is the exception: removed at the end of its 4.0 s path even in view | `overrun` false; `_BONUS_DRONE_LIFE` 4.0 | A |
| The player's EMP Blast holds a route ship where it is: path, turning and clock stop, its running action is cancelled, it can still be shot, then it goes on. The cancelled attack does not come back | `_emp_hold()` | A |
| Route ships ignore the difficulty setting (link) | `base_enemy.gd` `_resolve_difficulty()` | G, R |
| Ally Fighters and asteroids fly routes too; asteroids have no actions | `script_for_script()` null for other roots | A |
| A Carrier's cue-launched drones vanish when it leaves; a Laser Tender's do not | `children_die_with_ship()`, lint L15 | A |

Overlap check: gun / dash / ordnance details belong to `ENEMY.md`; the page should say only "each family has its own actions" and link
R's table (verified: 15 families named there).

### 2.3 `skill_challenges`

| Rule | Proof | Text today |
|---|---|---|
| A window opens at a set time of a stretch; nothing on screen says so | event `trigger_time`; `TODO` in `skill_challenge_runner.gd` `_run()` | S, I 4 |
| Its danger is what the level already sends: neither challenge brings its own hazard | `hazard_pattern` null in both resources | I 4.4 |
| Hull damage spoils it. A hit taken by a shield or temporary health does not | listens to `EventBus.player_health_changed` only | S |
| The first hull change inside the window is only taken as the starting value | `_on_player_health_changed()` `_last_known_health < 0` | S, `discrepancies.md` (undecided) |
| Healing never spoils it | `current < _last_known_health` | nowhere |
| At the end it pays the clean bonus, or the smaller one after a hit. The combo does not multiply it | `clean_bonus` / `partial_bonus`; `_on_skill_completed()` adds `bonus` as is | S (the "not multiplied" part is **not** said) |
| Clean also gives three combo steps and refills the bar | `combo_step * 3.0` | S |
| **The window runs on while the game is paused** | `create_timer(challenge.duration)`: Godot's default `process_always` is true | nowhere, see 3.2 |
| The setting makes no difference: neither event has a mask | L1, no `difficulty_mask` on the events | nowhere |

| Challenge (L1) | Stretch, start | Window | Clean / hit |
|---|---|---|---|
| ASTEROID CORRIDOR | `deep_space`, 10.0 s | 4.0 s (default) | 500 / 150 (defaults) |
| BULLET WEAVE | `planet_approach`, 70.0 s | 5.0 s | 700 / 200 |

The names are never shown to the player. "ASTEROID CORRIDOR" runs in deep space, not in the asteroid belt. No test covers
`SkillChallengeRunner` (only the signal's shape in `tests/unit/test_event_bus.gd`).

### 2.4 `difficulty`

| Rule | Proof | Text today |
|---|---|---|
| Four levels: Easy, Normal, Hard, Very Hard; Normal is the default; saved | `settings_state.gd` `DIFFICULTY_VALUES`, `DEFAULT_DIFFICULTY`, `user://settings.cfg` | G autoload table |
| Chosen in the pause menu → Settings, wherever that menu exists (hub, mission, Infiltration; the race has none) | `settings_panel.gd` row 2 | A / game-structure ("ESC → Settings") |
| It changes how enemies act: how long they warn, how often they attack, how well they aim and lead, how fast they decide, how squads coordinate, how rockets guide | `EnemyDifficulty.FACTORS` | G by family; **the table is in no document** |
| It never changes HP, damage, ship speed, size or reach | `test_difficulty_identity.gd` `FORBIDDEN_FIELDS` | G, R |
| Warnings never get shorter than 0.25 s and decisions 0.1 s, unless the Normal value is already below | `GLOBAL_FLOORS`, `_tuned()` | G |
| Some tactics switch on by level | `DIFFICULTY_VALUES` in the configs (list below) | G, R |
| An enemy keeps the level it appeared with | `_apply_difficulty()` once, at the first `_enter_tree()` | G |
| **Hub:** a change reaches the next enemies to appear, the next random encounter and its interval; living groups keep theirs. The first random encounter's time is fixed when the hub loads | `EncounterDirector.difficulty()`, `setup()` | O |
| **Mission:** read once when the mission loads. A restart (also after GAME OVER) reads it again | `Level1Director._ready()` | A, G |
| In a mission, ships on paths always play as on Normal; the level itself changes: extra ships, extra or missing attacks | `_resolve_difficulty()`, `difficulty_mask` | A, R |
| In a mission, the ships with their own motion **do** take the level: Space Fortress, turret pair, jamming tower and its linked turrets. The Fortress's escorts fly paths, so they do not | `WaveManager._spawn_ship()` stamps `difficulty_override`; L1 `motion` = 1 on `assault_pair`, `space_fortress`, `jamming_structure`, `jammed_pair` | Fortress `ENEMY.md`; **A and R say the opposite by omission**, see 3.1 |
| It does not touch the race, hazards, asteroids, pickups, the player, points or star thresholds | no reader in `assault/scenes/race`, `hazards`, `global/pickups`, `score_tracker.gd` | nowhere |
| Enemies with no difficulty of their own: Bonus Drone, Salvage Drone, Laser Emitter, Power Source, Shield Generator | `EXEMPT` in `test_difficulty_roster.gd` | G |

`FACTORS` (Normal is 1.0 everywhere):

| Category | Easy | Hard | Very Hard | What it scales |
|---|---|---|---|---|
| `decision` | 1.4 | 0.8 | 0.7 | re-plan, reposition and notice times |
| `telegraph` | 1.3 | 0.85 | 0.8 | warnings |
| `cooldown` | 1.3 | 0.8 | 0.75 | time between attacks |
| `coordination` | 1.5 | 0.8 | 0.8 | squad waits |
| `lead` | 0.6 | 1.2 | 1.2 | aiming ahead of the player |
| `spread` | 1.3 | 0.8 | 0.8 | scatter |
| `guidance` | 0.75 | 1.15 | 1.2 | rocket turning (ceiling 1.76 rad/s) |
| `accuracy` | × 0.5 | + 0.15 | + 0.15 | aim quality, kept in 0..1 |

Switches (Easy / Normal / Hard / Very Hard), all in the family's config: `max_concurrent_attacks` 1/2/3/3 (Carrier, Fortress,
Dreadnought); `critical_max_concurrent_attacks` 2/3/4/4 (Fortress, Dreadnought); `heat_limit` 3/4/4/4, `boost_takes_cover` from Normal,
`vent_takes_cover` Very Hard (Heavy Gunship); `side_beam_answer` Very Hard, `guard_seconds` 3/6/7/8 (Carrier); `danger_side_bonus`
0/250/350/450 (Fortress); `herds` from Normal (Dreadnought); `goes_round_cover` (`enemy_rocket.gd`), `swaps_blocked_dumb` from Normal;
`link_cooldown_factor` 0.9/0.75/0.7/0.65 (jamming tower); `pulse_lock_seconds` 0/0/0/1.0 (Hacker Frigate); `fake_chance`
0.15/0.35/0.45/0.6, `reverse_chance` 0.2/0.35/0.45/0.5 (Razor Drone); `decoy_telegraph` Very Hard, `min_bearing_change` 45/45/50/60,
`random_candidates` 3/3/4/5, `seed_jitter` 15/15/20/25 (Sniper). These are per element: the page should name the idea and link.

Hub numbers by level belong to `encounters` (2.5). Level 1's variants (A table, 11 rows) were compared with L1: all masks and times
match. Undecided / unclear: every number is a judgement, never play-tested (`enemy_difficulty.gd` header). The Settings panel does not
tell a player in a mission that the change waits for a restart.

### 2.5 `encounters` (Open Space hub only)

**Kinds** (`EncounterDefinition.Kind`): patrols that live in the sector (AMBIENT, 16), groups that come for you (DYNAMIC, 13), and the
Salvage Drone (EVENT).

Patrols (`EncounterCatalog.hub_ambient()`, exports of `sector_hub.gd`; `sector_hub.tscn` overrides none of them). "Sees" is
`perceive_radius` from the **ship**, "loses" is `lose_radius`, leash is computed by `leash_for()`:

| Id | Who | Distance from hub, bearing | Sees / loses | Leash | Threat | Returns |
|---|---|---|---|---|---|---|
| `swarm` | 4 Swarm Drones | 1300, 90° | 380 / 620 | 1800 | 4 | 150 s |
| `razor` | Razor Drone | 1300, 270° | 450 / 700 | 1800 | 2 | 150 s |
| `fighters` | 2 Fighters | 1500, 180° | 540 / 900 | 1800 | 4 | 150 s |
| `gatlings` | 2 Gatling Interceptors | 1500, 0° | 560 / 900 | 1800 | 6 | 150 s |
| `sniper` | Sniper | 1700, 135° | 700 / 1300 | 2100 | 4 | 150 s |
| `bomber` | Bomber | 1700, 45° | 650 / 1700 | 2500 | 4 | 150 s |
| `ram_support` | Ram Corvette, Support Ship | 1700, 225° | 600 / 1300 | 2100 | 7 | 150 s |
| `missile_corvette` | Missile Corvette | 1900, 315° | 720 / 1500 | 2300 | 5 | 150 s |
| `mine_layer` | Mine Layer | 2600, −22.5° | 650 / 1500 | 2300 | 5 | 150 s |
| `laser_tender` | Laser Tender | 2600, 112.5° | 700 / 1600 | 2400 | 4 | 150 s |
| `twin_pair` | 2 Twin-Laser Drones | 2600, −157.5° | 650 / 1500 | own rules | 6 | 150 s |
| `hacker` | Hacker Frigate | 2600, 67.5° | 760 / 1600 | 2400 | 6 | 150 s |
| `heavy_gunship` | Heavy Gunship | 2600, 157.5° | 900 / 1500 | 2300 | 10 | 150 s |
| `carrier` | Carrier | 3400, −112.5° | 1100 / 1800 | own rules | 16 | never |
| `space_fortress` | Space Fortress | 4200, −45° | 1400 / 2600 | own rules | 30 | never |
| `dreadnought` | Dreadnought | 4800, 135° | 1100 / 1800 | own rules | 30 | never |

Not encounters: the turrets, generator, power source and fence of the derelict site, and the two jamming towers; they are placed in
`sector_hub.tscn`, never respawn and are never cleaned up.

| Rule | Proof | Text today |
|---|---|---|
| A patrol idles round its anchor until you come within its sight range; there is a short notice beat before it fights | `anchor_idle.gd` `update()`; `notice_time` 0.35 s, 0.6 Gunship and Carrier, 0.8 Fortress and Dreadnought | O |
| When one member notices, the whole group does (twin drones excepted) | `Encounter._tick_unit_reengage()` | O |
| **Shooting a patrol that has not noticed you does not wake it** | `notify_damaged()` returns unless RETURNING; no other caller reacts to damage | nowhere; see 3.2 |
| It fights until you pass its lose range; then it chases 2 s more, and searches your last known place for 5 s | `TRACK_GRACE` 2.0, `SEARCH_SECONDS` 5.0 | O |
| No chase beyond grace and no search within 1000 px of the hub centre | `NO_SEARCH_RADIUS`, `_in_no_search_disc()` | O |
| Coming back into sight during the search restarts the fight after half the notice time | `REENGAGE_NOTICE_FACTOR` 0.5 | O |
| One member beyond the leash: the whole group goes home, and nobody notices you until all are home | `_tick_unit_leash()`, `hold_home`; only `_leashed` clears at `home_radius` | O |
| Hitting a group on its way home brings it back, but only ships within 0.75 of the leash | `DAMAGE_REENGAGE_LEASH_FRACTION` 0.75 | O |
| Carrier, Space Fortress, Dreadnought and Twin-Laser Drones keep their own return rules everywhere | `BESPOKE_SCENES` | O |
| A destroyed patrol returns after 150 s, only while you are farther than its reach + 1200 px from its anchor and fewer than 48 ships live | `respawn_seconds`, `_tick_cleanup()` | O (without the 48) |
| A destroyed Carrier, Space Fortress or Dreadnought stays gone until the hub is loaded again; nothing about encounters is saved | `respawn_seconds` 0; no save call | O (first half) |
| Random groups start coming 45 s after the hub loads, then 90-150 s after each arrival. A refused try is repeated after 5 s; clearing any group gives at least 40 s of quiet | `FIRST_DYNAMIC_SECONDS`, `DYNAMIC_INTERVAL_*`, `RETRY_SECONDS`, `RELAX_SECONDS` | O |
| They come only while you are more than 2000 and at most 6000 px from the hub centre | `safe_radius`, `sector_radius` | O |
| At most 2 such groups and 12 such ships at once, and one Carrier, one Heavy Gunship, two Snipers, one Mine Layer among them | `max_dynamic_encounters`, `max_dynamic_members`, `TYPE_CAPS` | O |
| A threat budget: everything fighting you plus every random group present, plus the new one, must not exceed it. So nothing joins a Space Fortress or Dreadnought fight on Normal | `try_spawn()`; `difficulty_budget` 30; both bosses 30 | O (rule), R |
| `convoy` and `carrier_escort` gather near the derelict site when you are within 2500 px of it, else ahead of you | `RelativeTo.OBJECTIVE`; `objective_max_player_distance` 2500; `EncounterObjective` at (2520, 1040) | O (without the 2500) |
| They appear out of sight, 1200-2000 px from you, clear of planets, pickups, hazards and by 1200 px of any other group's anchor, and head for you | `placement_context.gd`; `engage_on_spawn` | O |
| They stop looking for you 20 s after appearing if they never come within their lose range | `INBOUND_MAX_SECONDS` 20.0 | nowhere |
| If you leave them, they are removed after 30 s: you beyond reach + 1200 px of the anchor, none fighting, each at least 1200 px from you, none hit | `tick_dwell()`, `cleanup_seconds` | O |
| Nothing is removed for leaving the screen | `_tick_cleanup()`; `test_open_space_no_camera_despawn.gd` | O, PROJECT.md |
| When half of a group is destroyed, or its Support Ship, the rest pull together for 2.5 s and then attack again | `BREAK_LOSS_FRACTION` 0.5, `LINCHPIN_KINDS`, `REGROUP_SECONDS` | O (reinforcement only), G |
| A broken `strike_group` calls a Carrier once, already fighting, placed about 1300 px from you; it tries for 30 s | `carrier_reinforcement()`, `REINFORCEMENT_WINDOW` | O |
| Ships launched by a member belong to its group and share its rules | `_adopt()` | O |
| Salvage Drone: every 120-200 s one appears 1250 px ahead, never during a fight; unnoticed it is removed after 90 s + 10 s | `SALVAGE_*`, `event_life`, `event_cleanup_seconds` | O; its `ENEMY.md` |

Random groups (weight, threat; both recomputed from `threat_cost` in the configs, all match O): `scout` 4 / 4; `sniper_ambush` 2 / 13;
`heavy_patrol` 2 / 19; `convoy` 1 / 25; `swarm_sniper`, `bomber_fighters`, `support_ram`, `carrier_sniper`, `gunship_swarm`,
`corvette_fighters`, `carrier_escort`, `carrier_missiles` 0.5 each / 7, 8, 7, 20, 13, 9, 22, 21; `strike_group` 0.25 / 25.
Sum of weights 13.25.

By difficulty (`EnemyDifficulty.DIRECTOR`, `COMMS`): budget 20 / 30 / 38 / 45; extra for the reinforcement 11 / 16 / 20 / 24; first group
60 / 45 / 40 / 35 s; interval × 1.3 / 1 / 0.85 / 0.75; `react_cooldown` 4.5 / 3 / 2.4 / 2.4 s; `claim_slots` 1 / 2 / 2 / 2. On Easy, groups
above 20 (`convoy`, `strike_group`, `carrier_escort`, `carrier_missiles`) never come: rolling one only costs a 5 s retry.

### 2.6 `race`

Values: the player's participant is made in code (`race_level_config.gd` `RaceParticipant.new()`), so it has the class defaults.

| Rule | Proof | Text today |
|---|---|---|
| You race six rivals to a finish line, 18,000 units away; one unit is one pixel of track | `race_level_1.tscn` `Finish` at y −18000 sets `track_length`; six racers | nowhere (only "finish line") |
| It starts at once, no countdown; everyone starts level, side by side | no start code; all `track_y` 0, `RaceWorld.get_screen_y()` | nowhere |
| You always fly forward; steering is sideways plus a band 280 px ahead and 160 px behind the rest line, which does not change your place | `band_ahead`, `band_behind`; `track_y` ignores screen y | nowhere |
| Top speed starts at 220 and can reach 600; a boost pad adds 70 | `base_top_speed`, `max_top_speed`, `panel_gain` | nowhere |
| It falls by 22 per second, except for 1.5 s after a pad, and never below 220 | `decay_per_sec`, `grace_after_panel` | nowhere |
| A hit costs 90 top speed. For you only a hit that hurts the hull; for a rival also one its shield takes | `loss_per_hit`; player `_on_health_changed()`, rivals `DamageReaction.on_hit` before the shield | nowhere |
| A pad also leaps you 650 units forward, at once; braking does not weaken the leap | `panel_lunge`, 2600 units/s | RH (650) |
| A pad works for one ship, then is off for 2.0 s for everyone | `disabled_duration` | nowhere |
| Its side frames cost 15 and push you aside | `wall_damage`, `wall_pushback` | nowhere |
| Hold Shift to brake to 0.3 of your speed, to time a laser | `brake_throttle`, `race_brake` | A, RH |
| Side walls and stands cost 15 and knock you back, at most every 0.6 s | `wall_barrier.gd` | A ("collision pieces") |
| Two ships that touch (36 px) each take 10 and are pushed apart, at most every 0.8 s per pair | `BUMP_*` in `race_level_config.gd` | nowhere |
| Walls, asteroids and burning lasers destroy any ship at once, shield or not | `hazard_system.gd` | A, RH |
| Rockets break walls (60 HP) and asteroids; nothing breaks lasers | `race_wall.gd`; HurtBox accepts type 1 | RH |
| Lasers: 1.1 s warning, then charge, 1.2 s deadly, dissolve, 1.8 s dark. Only the dark gap is safe | `race_laser.tscn`; `is_safe_to_cross()` | RH (without charge and dissolve) |
| A pad with a wall or rock up to 650 ahead in its lane (within 150 px) is a trap; rivals refuse it, you have to rocket the wall | `panel_is_trapped()` | A, RH |
| Rivals brake for lasers and dodge the other hazards; one that is destroyed is out | `race_ship.gd` | A |
| Position = distance covered, best first, shown live as YOU / CPU, with your top speed | `RaceDirector._physics_process()`, `race_hud.gd` | A |
| The race ends when **you** cross the line; your place counts the rivals already across. Any place is "FINISH!" | `notify_finished()`, `_on_finished()` | nowhere |
| Being destroyed ends it too: "DESTROYED Restarting…", and 2 s later the race starts again | `fail_race()`, `_on_race_failed()` | RH says "instant" |
| It gives no stars, no score, completes nothing and does not return to the hub | `race_finished` has one listener, the HUD; no `MissionState` call | S ("records no score") |
| The difficulty setting changes nothing here | no reader under `assault/scenes/race/` | nowhere |
| Not reachable from the hub | absolute `scene_path` in `fortuna_station_01_race_mission_first_cup.tres` | game-structure *Known problems* |

Per racer (stay in `RACER.md`): `max_top_speed` 600 Pacer and Booster Gold, 560 Fang, Bogomol, Reacher, 480 Isac; HP 60-90;
`decay_per_sec` 16 Booster Gold, 14 Isac.

Placed track pieces: 15 pads (one trapped), 3 walls, 1 asteroid, 1 horizontal and 1 vertical laser. Several are named `WallTest1`,
`AsteroidTest1`: they look like test placements. `obstacle.tscn` is placed nowhere. No test covers any race rule.

Undecided: what winning means (the mission text says "Win race against other racers", any place finishes); how the player leaves.

## 3. Contradictions (not yet in `discrepancies.md`)

### 3.1 The document is wrong

| Document | It says | The code does |
|---|---|---|
| A *Difficulty variants of a layout*; R *Roster at a glance* → **Difficulty** | mission difficulty is only what the layout contains | the Space Fortress, the turret pair, the jamming tower and `JammedPair` also take the level's numbers: `WaveManager._spawn_ship()` stamps `difficulty_override` and `BaseEnemy._resolve_difficulty()` uses it for a ship without a `RouteFollower` |
| A *Scoring* | the escape penalty spares only a source with `counts_as_escape` false, "currently only the bonus drone" | nine more configs have it false: `defense_turret`, `heavy_emplacement`, `power_source`, `shield_generator`, `laser_emitter`, `jamming_structure`, `sector_jammer`, `pulsed_jammer`, `salvage_drone` (S has it right) |
| A *Scoring* | the combo multiplier "decays over time" | it does not shrink: `score_tracker.gd` `_process()` resets it to 1.0 when the timer runs out |
| A *Levels & director*, "The climax" | the level will not complete until the enemy container is empty | after `enemies_cleared_timeout` (10 s in `CloudDescent`) `_wait_enemies_cleared()` frees what is left and goes on |
| RH *The hazard contract* | the player's contact is an "instant restart" | `race_level_config.gd` `_on_race_failed()` waits 2.0 s |
| A *Race sub-mode* | the track scrolls at the player's top speed | at `top_speed × cruise_factor` plus the pad leap (`race_participant.gd`, `race_world.gd`) |
| I 4.3 (diagram) | `LevelDirector` fires the challenge | `Level1Director._physics_process()` does (the sentence above the diagram is right) |
| I 3.1 | five signals are connected | a sixth, `EventBus.boss_escort_spawned`, is connected in `start_tracking()` |
| G *Specialists A* | the Sniper's `min_bearing_change` 60, `random_candidates` 5, `seed_jitter` 25 are Very Hard values | true, but Hard changes them too (50 / 4 / 20 in `sniper_config.gd`) |
| O 3.3 | the Hacker "is the last brain in `EnemyContainer`"; the Gunship and Carrier "are the last two"; the Fortress "is the last", with counts 16 groups / 22 brains | only the Dreadnought paragraph is true today (17 / 23). Each phase left its own "last" |
| `docs/game-structure.md` *Open Space Hub* | every hub enemy belongs to an encounter | the derelict site's turrets and the two jamming towers are placed in `sector_hub.tscn`, in no `Encounter` |

Stale code comments seen: `skill_challenge_resource.gd` (lives in a `LevelSection.skill_challenges` array; shown in a prompt),
`race_participant.gd` `cruise_factor` ("Player ignores this"), `level_director.gd` and `base_enemy.gd` (`EnemyPathMover`, already
listed as one row).

### 3.2 The code may be the wrong side (owner decides)

| Where | What does not match | To decide |
|---|---|---|
| `skill_challenge_runner.gd` `_run()` | the window uses `create_timer()`, which runs on while the game is paused, although everything else in a mission stops. Pausing for the length of the window pays the clean bonus | should the window stop with the game |
| L1 `DeepSpace`, `wave_manager.gd` `advance()` | the 3.5 s wave (Heavy Gunship) stands before the 2.0 s and 3.0 s waves, so those two wait until 3.5 s. Their delays are then already spent (`overshoot`), so five Fighters, five drones and the turret pair appear on one tick with the Gunship, without stagger. The lint and the timeline dock (`trigger_time`) show them at 2.0 and 3.0 s. The order was kept on purpose when the level was converted; the lost stagger is not mentioned anywhere | sort the waves, or keep it |
| `assault_layout.gd` `level_seed` | the layout exports a seed that nothing reads; `WaveManager.level_seed` is used. Today both are 0x5EED15, so an edit in the layout has no effect | connect or remove it |
| `race_level_config.gd`, `race_hud.gd` | after "FINISH!" nothing happens, and the race scene holds no pause menu (it is in `hud.tscn`, which only `Level1Director` adds). There is no way back to the hub | what follows a race |
| `player_fighter.gd` `_on_health_changed()` in a race | losing all hull (a mine, a wall, a rival's gun) also opens the Assault GAME OVER screen and pauses the game, on top of "Restarting…"; the race reloads after 2 s behind it, still paused. By reading, not run | one of the two |
| `anchor_idle.gd` `notify_damaged()` | an idle patrol shot from beyond its sight range does not react | should a hit wake it |
| `Finish` in the race | the mission text asks for a win; any place finishes | does the place matter |
| L1 `StationAssault` | after 240 s the boss vanishes and the mission goes on, with no message | is it a rule or a safety net |

## 4. Duplicates, and the internals file

| Fact | Places | Best copy |
|---|---|---|
| What scores, combo, penalties, popup texts and colours | S; A *Scoring*; I 3.3-3.6, 4.5, 5, 7 | S |
| Skill challenge values | S *Values set per level*; I 4.4; I 4.2 (fields) | move to `skill_challenges`; S links |
| Escort scoring | S; A *Scoring*; I 3.4; G *Boss reinforcements* | S for the rule |
| Section / wave / clock | A *Wave / spawn system*, *The level clock*; I 2.1-2.2 | A for code (exact); I is easier to read |
| Spawn order of one ship | I 2.3; A *Wave / spawn system*, *Route spawning* | I 2.3 (a clean numbered list); A has the detail |
| How a route ship leaves | A *Flying a route*; I 2.4; R *Quick Rules* | A |
| Level 1 bonus drones | A twice; I 2.6; S | S for the player, code comment for the rest |
| Mission difficulty | A *Difficulty variants*; G bullet 2; R | `difficulty` |
| Random encounters by difficulty | O; R | `encounters` |
| Trapped panel, brake, lethal contact | A *Race*; RH | `race` for the rule, RH for the pieces |
| Lint rules | A table; PROJECT.md *Conventions*; `.claude/rules/levels.md` | A table |
| Test duties for difficulty | G; `tests/README.md` *Difficulty in tests* | `tests/README.md` |

**What to do with I (22,400).** Split it and delete the file:

- *Keep as code description* (about 8,000): 1, 2.1-2.5, 3.1-3.5 and the table of 5. Destination: a "Scoring code" and a "One spawn,
  step by step" section in the new layout architecture file, or a small `architecture/modules/assault_scoring.md`. Leave out the long
  code excerpts of 3.2-3.5: they are copies of `score_tracker.gd` and age.
- *Move:* 4.1-4.3 to `skill_challenges` *Implementation*; 4.4 to its *Stats*.
- *Drop as history:* 6 (3,600; the text says so itself) and "No longer: wave-index collision". Before dropping, keep three facts:
  `section_loaded` must be emitted before any spawn of the new section; `add_child` and the shard's announcement are both deferred, in
  this order; `_on_enemy_freed()` needs its `is_instance_valid` guard.
- *Drop as duplicate:* 3.6, 4.5, 7 (survival ticks, late missile kills are in S or trivial).
- Files that name it and must change: `docs/README.md`, PROJECT.md, `discrepancies.md` (4 rows), A, `game-reference.md` (Skill
  challenges row), `standards/templates/system.md`, S. Four rows of `discrepancies.md` quote I: when the sentences go, the rows must
  be re-worded, because the question to the owner stays open.
- **Undecided markers in S must survive** the move of the challenge text: S has six; the one on the first hit in a window goes to
  `skill_challenges`.

## 5. History markers

| Passage | "Phase n" / "Ph n" | task keys (`t5`) | `§` | plans / DECISIONS | headings with a marker |
|---|---:|---:|---:|---:|---:|
| A (these lines) | 51 | 66 | 6 | 7 | 11 of 20 |
| G difficulty | 14 | 23 | 7 | 8 | 1 of 1 |
| O 3.3 | 32 | 30 | 10 | 3 | 0 (but 19 bold leads, such as "**Heavy ships in the hub (Phase 10, t10).**") |
| I | 1 | 0 | 6 | 0 | 0 |
| R shared | 3 | 0 | 2 | 0 | 1 |
| RH | 4 | 0 | 0 | 0 | 1 |

Counts are from a script and approximate. The `§` in I are its own sections; elsewhere they mostly point into plans.
Examples: `### The level clock (Phase 15 t5)`; "Gate ... *(retired in Phase 15 t20b)*"; "the seven combinations ... (Phase 14 t9, §2.9)";
"plan §2.20"; "(t10b, → *Layout lint*)"; "owner choice 5"; "§42 acceptance replay". Also history without a marker: "(was
`pattern.accuracy = 0.0`)", "The old ... bodies are deleted", "level 1's lint fell from about 1.07 s to 0.40 s".

Renaming these headings breaks links in: `.claude/rules/levels.md` (5), `.claude/rules/open_space.md` (4, to the long 3.3 anchor),
`game-reference.md`, `standards/gdscript.md`, `tests/README.md` (2), big asteroid `HAZARD.md`; and prose references such as
"→ *Layout lint*" that no test catches.

## 6. Traps that are easy to lose

| Trap | Where |
|---|---|
| A spawn for only some difficulties goes **last** in an existing wave, or the Normal seeds after it move | A *Difficulty variants* |
| Any new script that spawns ships must seed them before `add_child()` and be listed in `SEEDED` or `EXEMPT` | A *The level clock* |
| Three scripts must not name `RouteFollower` / `WaveManager` (`laser_tender.gd`, `carrier_hangars.gd`, `carrier.gd`), nor `base_enemy.gd` the follower's class: a script cycle leaks at exit | A *Cues and route actions* |
| Editor-side code never calls `instantiate()` on an enemy scene | A *Cues*, *Level layouts* |
| A moving action hangs on a hold-0 stop, never on a time cue; every Bomber drop needs a `bay` cue 0.3-0.6 s before it | A *Levels are layouts*, *Cues* |
| Waves fire in child order, not by time (and see 3.2) | A *The timeline dock*, *Levels & director* |
| A pickup or interactable sent through `WaveManager` counts as an escape: place it in the level scene | A *Levels & director* |
| The lint does not check that a ship of a timed stretch is gone before the next "clear" stretch ends (**Known gap**), nor an EMP hold, nor `OWN` spawns in the density | A *Layout lint* |
| A Carrier's route must outlast its launched drones (L15) | A *Layout lint* |
| `LayoutBudget` is one for all difficulties | A *Layout lint* |
| Compiled formations are shared: `Level1Director` duplicates them; a new director has to as well | A *Levels & director* |
| Retiming a wave near the Carrier can fail `test_level1_patterns.gd` | A *§20 patterns* |
| `SettingsState.DIFFICULTY_VALUES` looks like a difficulty map and is not | G |
| A subclass's map constant needs a suffix; a tuned field a host overwrites must carry the difficulty itself | G |
| A shortened period must stay longer than the busy time of the weapon, or the harder level fires less often | G *Heavies* |
| Tests write config through `privatise_config()`, never `ShipConfig.privatise(enemy)` | G, `tests/README.md` |
| New hub patrols are appended after the last draw; a `JammingStructure` goes under `EnemyContainer`, never `TacticalSpace`; an unknown hazard kind counts as radius 0 in the sweep | O *Adding something to the hub* |
| `hub_dynamic()` is append only: the roll walks its order | O, `encounter_catalog.gd` |
| Never remove a hub enemy by camera, screen or distance | O *Cleanup and respawn* |
| An ANCHOR entry's jitter must stay the full circle, or a placement can never leave the view floor | O *Pacing* |
| `disabled_duration` of a pad must be longer than `retrigger_cooldown` | only `dash_panel.gd` |
| Offsets in waves and formations are design units, routes view pixels | R intro, *Quick Rules*; A |
| "Never seen by a person": the dock, the drawings, the default routes; all difficulty and encounter numbers never play-tested | A, G, O |

## 7. How to split assault.md

Yes, split. A is 172,450 bytes; the passages of this audit are about 84,000 of it, and 67,000 of those describe one closed
subject that somebody who works on the player ship, projectiles or hazards never needs.

| New file (`docs/architecture/modules/`) | From A | About, after moving rules and history out |
|---|---|---|
| `assault_levels.md`: spawn and clock, `LevelDirector`, layouts, compiler, masks, lint, budget, dock, templates, Level 1's own section, the kept parts of I | *Wave / spawn system* (without `BaseEnemy`), *The level clock*, *Levels are layouts*, *Level layouts*, *Difficulty variants*, *Layout lint*, *The timeline dock*, *Levels & director* (46,000 + 8,000 of I) | about 38,000 (estimate) |
| `assault_routes.md`: route data, frame, follower, actions, spawning of routes | *Enemy routes*, *Flying a route*, *Cues and route actions*, *Route spawning*, *Asteroids, allies ...* (22,000) | about 12,000 (estimate), when the family bullets (9,000) go to the `ENEMY.md` files |

- Why two: a level author needs the first and hardly the second; somebody who writes an action for an enemy needs only the second.
  If the first drafts together stay near 45,000, one file would also do.
- Stay in A: intro, directory map, player, enemies, projectiles, hazards, *Race sub-mode* (code part, 2,000), *GUI*, *Scoring* as a
  pointer. The `BaseEnemy` block (4,350) belongs to *Enemies*.
- Do not split off a race file: what is left of its code text is short, and RH and the six `RACER.md` hold the rest.
- O 3.3 has the same problem: 36,900 of 93,900 under one heading that is a list of ships. After the rules move, give it plain
  sub-headings (*Patrols*, *Places in the sector*, *The encounter director*, *Adding something to the hub*).
- Order of work: create the system pages first, then move code text, then rename headings, with the links of section 5 in the same change.
- Level 1's own facts (variants, patterns, climax, budget: about 9,500) have no home until `docs/game/missions/edelia.md` exists.
  Keep them together under one heading so a later phase can lift them out in one piece.

## 8. Not covered

- Nothing was run; the 3.2 rows on pausing and on the race's GAME OVER screen come from reading.
- Whether each family bullet of *Cues and route actions* is already in its `ENEMY.md` was not compared line by line.
- The hub clearance numbers, Level 1's pattern timings (Carrier gone by 85 s and similar) and lint counts were not recomputed.
- Per-enemy difficulty levers were read for the Fighter and the Space Fortress only; the switch tables for all families.
