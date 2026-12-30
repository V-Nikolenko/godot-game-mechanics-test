# Waves and level layouts — how an Assault mission runs

**Status:** Implemented

An Assault mission is a chain of stretches. Each stretch sends waves of ships and timed events on a clock the player cannot
speed up, and moves on when its own end rule is met, not when you have beaten what it sent. Survive the clock, decide what to
destroy before the next stretch arrives, and know what a stretch does with the ships you left alive.

**Concepts:** [scoring](scoring.md) (wave clear bonus, escapes) · [enemy routes](enemy_routes.md) (how one ship flies) · [skill challenges](skill_challenges.md) ·
[difficulty](difficulty.md) · [hazards](../../../assault/scenes/hazards/laser_ray/HAZARD.md) (laser columns and wall)

**On this page:** [A mission is a list of stretches](#a-mission-is-a-list-of-stretches) ·
[How a stretch ends](#how-a-stretch-ends) · [What is left over](#what-happens-to-ships-and-waves-left-over) ·
[Waves](#waves) · [Where a ship appears](#where-a-ship-appears) · [Events](#events) ·
[The same every time](#the-same-every-time) · [How a mission ends](#how-a-mission-ends) ·
[Rules for the author](#rules-for-the-author-of-a-level) · [Interactions](#interactions) · [Stats](#stats) ·
[Level 1](#level-1) · [Implementation](#implementation)

## Design

### Rules of play

#### A mission is a list of stretches

A mission is a fixed list of **stretches**, played in order. Each stretch has its own background, its own waves and its own
events. Nothing but the last stretch's end finishes the mission. The player's death ends the attempt (see
[How a mission ends](#how-a-mission-ends)).

Everything in a stretch runs on its clock. The clock stops while the game is paused, and it never waits for the player.

#### How a stretch ends

A stretch ends in one of three ways, chosen per stretch:

| Ends | When | What it waits for |
|---|---|---|
| **After a time** | a set time after the stretch began | nothing: ships may be alive, waves may be unstarted |
| **After its last wave** | the moment its last wave has started | nothing: the ships of that wave are only just arriving |
| **When all is gone** | after the last wave has started, once nothing is left on the field | everything left to leave or die, then a short pause before the next stretch |

The first two are plain timers. The third is a fight: it is the stretch to use for a boss, or for a final push the player has to
finish. Its rules:

- **"Gone" counts more than ships.** Everything that lives among the enemies counts: enemy rounds, mines, rockets and
  asteroid shards as well as ships. A mine that never goes away holds the stretch.
- **A ship still due to arrive counts too.** A ship held back by a delay keeps the stretch open until it has appeared and gone.
- **It never waits for ever.** Each such stretch has a time limit, counted from the moment its last wave started. When the limit
  runs out, everything left is removed at once and the mission goes on. A boss stretch has a long limit, because the fight is
  the stretch; an ordinary one has a short limit that only catches stragglers.
- **Removal is an escape.** Each ship removed this way counts as one that got away for [scoring](scoring.md): it spoils its
  wave's bonus and cuts the combo, unless it is one of the kinds that never cost anything when they leave.

The climax of Level 1 follows these rules. It does not wait until the field is empty; it waits at most its limit and then
removes what is left.

> **Undecided:** the stretch with the Space Fortress has a long limit and nothing in the fortress's own behaviour ends the
> fight. When the limit runs out, the fortress is removed without a message and the mission goes on. Whether that is a rule
> or only a safety net is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### What happens to ships and waves left over

A stretch's end never clears the field by itself. What happens to what is left depends on how it ended:

| Ending | Ships on the field | Waves not yet started | Ships still due (delayed) |
|---|---|---|---|
| After a time | fly on into the next stretch | are lost for ever | still arrive, in the next stretch, when they were due |
| After its last wave | fly on into the next stretch | none left | still arrive, in the next stretch, when they were due |
| When all is gone | none left, or removed at the limit | none left | none left, or still arrive in the next stretch after the limit |

A ship that flew on belongs to the old stretch's wave for [scoring](scoring.md), which gives open questions there.

#### Waves

A **wave** is a group of ships that belong together for the wave clear bonus. It starts at a time counted from the start of its
stretch.

- **Waves come by the clock.** Destroying a wave quickly does not bring the next one sooner, and a slow player meets the next
  wave with the last one still alive.
- **Waves start in the order they are listed.** A wave listed behind one with a later time waits for it and starts at the
  same moment.
- **The members of a wave may arrive a moment apart.** A single ship can be delayed, a formation staggers its slots, a train
  sends copies one after another, and a mirrored twin comes with its partner.
- **A formation only decides where and when ships appear.** On routes the ships keep their shape as long as their routes run.
- **Clearing a wave is a scoring rule only.** It opens nothing and speeds nothing up. The bonus is
  [scoring's](scoring.md#wave-clear-bonuses).

> **Undecided:** in the first stretch of Level 1 a wave of heavy ships is listed before two earlier waves. The two earlier waves
> wait for it, and their own delays are already spent when they start, so their fighters, drones and turrets all appear at once
> together with the heavy ships. The editor's timeline and the checks show them at their own earlier times. The order was kept
> on purpose when the level was converted; whether the lost stagger is meant is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### Where a ship appears

A ship appears relative to the camera's **current** view, with shake left out. A ship meant to arrive from just beyond the edge
therefore stays beyond the edge however far the player has panned, and nothing pops into view. The camera pans only a limited
distance from its resting view (see Stats). A ship on a route starts at the first point of its drawn route.

#### Events

Events belong to a stretch and run on its clock, at a time counted from the start of the stretch. They are not waves: they count
for no wave bonus.

- **Laser columns.** A thin warning line appears, then the column charges, burns and dissolves. It hurts only your side, you and your
  allied fighters, and a hit is lethal. An enemy ship is never hurt by it.
- **The laser wall.** The opening wall of Level 1: a set of laser rays placed at the stretch's start. Like a column it hurts only you and your allied fighters.
- **Skill challenges.** A timed moment that pays a bonus for getting through unhurt: [skill challenges](skill_challenges.md).
- **Bonus Drones.** A drone that crosses the screen once and leaves. It belongs to no wave and costs nothing when it passes
  (see [scoring](scoring.md#bonus-drones)).

An event can exist at some difficulties only: [difficulty](difficulty.md).

#### The same every time

The same level at the same difficulty, with the same player movement, spawns the same ships on the same ticks at any frame rate:
ships use no random numbers, and the level clock counts steps of game time, not frames.

> **Undecided:** the drawn level has a field for a seed, and nothing reads it. The seed in use is kept elsewhere, and today
> both are the same number, so an edit of the field changes nothing. Whether to connect it or remove it is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### How a mission ends

After the last stretch, the mission plays a closing dialog, shows the debrief with the final score and stars (see
[scoring](scoring.md#the-end-of-mission-debrief)), saves the result and plays an exit cutscene. The first clear leads on to
Infiltration; a replay of a mission already cleared leads back to the hub.

When the player's hull is gone, the game pauses and shows GAME OVER. Continue restarts the mission from its first stretch.
Nothing else ends a mission.

#### Rules for the author of a level

A level is drawn in the editor as stretches, waves and events; the layout checks (lint) refuse a drawing that breaks these:

- A stretch that ends when all is gone may hold only what leaves by itself: ships on routes, with no mine, rocket or round that
  never ends. So a Bomber (mines) or a Missile Corvette (rockets) never goes in one; the lint rule that refuses it is L8, *clears in time*. A ship with its own motion, not a route, is allowed there only if it is on the list of those (today the Space
  Fortress).
- Ships without a route are only structures and bosses, and only those on the allowed list.
- No EMP source and no sector jammer in Assault.

How to draw and check a level is in [How to draw a level](../../architecture/modules/assault_levels.md#how-to-draw-a-level).

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Scoring | gets every spawned ship with its wave number; a leftover or removed ship escapes | [scoring](scoring.md) |
| Enemy routes | a ship on a route flies it from the spawn on, and leaves when it ends | [enemy_routes.md](enemy_routes.md#leaving) |
| Skill challenges | an event starts one at its time | [skill challenges](skill_challenges.md) |
| Difficulty | the layout is compiled at the mission's difficulty; some spawns, cues and events exist at some difficulties only | [difficulty.md](difficulty.md) |
| Hazards | laser columns and the wall are events | [laser ray](../../../assault/scenes/hazards/laser_ray/HAZARD.md) |

## Stats

| Property | Value | Setting |
|---|---|---|
| Stretch end | time, last wave, or all gone | `LevelSection.end_condition` |
| Length of a timed stretch | 30 s by default | `LevelSection.duration` |
| Limit of an "all gone" stretch | 10 s by default; 240 s in Level 1's Space Fortress stretch | `LevelSection.enemies_cleared_timeout` |
| Pause after "all gone" before the next stretch | 0.2 s | `LevelDirector._wait_enemies_cleared()` |
| Wave start time | seconds from the start of the stretch | `WaveResource.trigger_time` |
| Laser column warning, then lethal span | 3 s, then 4 s | `LayoutEvent.warn`, `active` |
| Pan of the camera from its resting view of 1280 × 720 | at most 100 px sideways, 380 px up or down | `ArenaCamera.H_LIMIT`, `V_LIMIT` |
| Life of a Bonus Drone | 4 s, at 1120 px/s | `level_1_director.gd` |

### Level 1

The one mission built today is Edelia's Orbit. Its drawing is `level_1_layout.tscn`. Times are from the start of the stretch.

| Stretch | Ends | Waves | Events |
|---|---|---|---|
| deep space | after 30 s | 32, from 0 to 29 s | laser wall at 0; laser columns at 6, 14 and 22; skill challenge at 10; Bonus Drone at 15 |
| asteroid belt | after 30 s | 7, asteroids only | none |
| station assault | when all is gone, limit 240 s | 1: the Space Fortress | none |
| planet approach | after 110 s | 33, from 2 to 106 s | laser columns at 10, 25, 38, 55, 78 and 98; Bonus Drones at 40 and 90; skill challenge at 70 |
| cloud descent | when all is gone, default limit | 24, from 0 to 76 s, opening with five Ally Fighters | laser columns at 8, 18 and 34; Bonus Drone at 25 |

No stretch of Level 1 ends after its last wave. The three open points of Level 1 are marked above: the Space Fortress's limit,
the order of deep space's waves and the unread seed.

## Implementation

### Owner scripts

`LevelDirector` (stretches), `WaveManager` (waves and spawning), `LevelSection` and `WaveResource` (data), `Level1Director`
(events, mission end), `AssaultLayout` and `LayoutCompiler` (the drawn level). The code is described in
[assault_levels.md](../../architecture/modules/assault_levels.md): [Spawning](../../architecture/modules/assault_levels.md#spawning),
[The level clock](../../architecture/modules/assault_levels.md#the-level-clock),
[The level director](../../architecture/modules/assault_levels.md#the-level-director) and
[Level 1](../../architecture/modules/assault_levels.md#level-1).

### Signals

`WaveManager.section_loaded` (before any spawn of the new stretch), `enemy_spawned(enemy, wave_index)`, `waves_complete`;
`LevelDirector.section_started`, `level_complete`. `ScoreTracker` listens to the first two.

### Data

`LevelSection`, `WaveResource` and `SpawnEntryResource` resources, compiled from the drawn `AssaultLayout`.

### Who uses it

Every Assault mission. Race missions are a separate mode: [race](race.md).

### Tests

`test_level_clock.gd` (the clock, delayed spawns, waits), `test_level_director_polling.gd` (the "all gone" wait),
`test_assault_determinism.gd` (same ticks, same ships), `test_layout_lint.gd` (the author's rules),
`test_level1_laser_columns.gd` (column times), `test_difficulty_layouts.gd` (Level 1 per difficulty).
