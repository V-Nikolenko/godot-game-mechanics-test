# Enemy routes — drawn paths and marked attacks

**Status:** Implemented

In an Assault mission every ship flies a path that the level's author drew, and it attacks only at points on that path
that the author marked. You can learn a ship's path, so you can learn where to stand.

**Concepts:** [waves and layouts](waves_and_layouts.md) (where and when ships appear) · [attack warnings](attack_warnings.md) ·
[jamming and EMP](jamming_and_emp.md) · [enemy behaviour](enemy_behaviour.md) (the brain that a route switches off) ·
[difficulty](difficulty.md) · [scoring](scoring.md)

**On this page:** [Who flies a route](#who-flies-a-route) · [The path](#the-path) · [Attacking at marked points](#attacking-at-marked-points) ·
[Dashes and charges](#dashes-and-charges) · [Leaving](#leaving) · [Jamming](#jamming) · [Ships that are launched](#ships-that-are-launched) ·
[Allies, asteroids and the Bonus Drone](#allies-asteroids-and-the-bonus-drone) · [Actions of each ship](#actions-of-each-ship) ·
[Interactions](#interactions) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

#### Who flies a route

In a mission every ship flies a drawn path, except bosses and fixed structures, which run their own logic. While a ship
flies its path its own mind is switched off: it does not notice you, does not choose a target, does not dodge hazards and
does not time its own attacks (see [enemy behaviour](enemy_behaviour.md#ships-on-a-route)). It still hurts when you touch it,
and you can still shoot it.

A ship that has no marked attack on its path does nothing but fly, and can still ram you by being in the way.

Outside missions, in the open-space hub, ships think for themselves. Everything on this page is about missions.

#### The path

- **The path is fixed in the world when the ship appears.** If the view pans afterwards, the ship does not shift with it.
- **A ship appears outside the view and ends outside it.** The editor's check fails a layout whose ship pops in or out in
  view (see [waves and layouts](waves_and_layouts.md)); the game itself does not enforce it.
- **The path may hold a stop.** The ship stops at a marked point of the path for a set time, then leaves it at the same
  speed or at another one. The first and the last point of a path cannot be stops. A new speed after a stop stays for every
  later leg.
- **Speed is set per path.** A leg can ease in and out, with the same travel time.
- **Facing.** The ship's nose follows its path, or points in a fixed direction, or turns at a steady rate to follow the
  player. An action can also turn the nose to you for a while and back (see below).

#### Attacking at marked points

- **A ship attacks only at marked points, called cues.** A cue starts one of the ship's own actions at a set time of the path, or
  at a set time after one of its stops. Every ship family has its own actions, see [below](#actions-of-each-ship).
- **An action that must happen at a fixed place hangs on a stop, not on a time.** A cue counted in time from the start of the path moves when the path's first leg moves; a cue on a stop stays at its stop. How to draw it: [assault_levels.md](../../architecture/modules/assault_levels.md#how-to-draw-a-level).
- **The point is fixed, the aim is not.** An action aims at where you are when it fires, so moving after the warning still
  matters. A dash or charge fixes its direction at the end of its warning.
- **A ship fires only while its centre is in view.** A shot that falls due outside the view is skipped, not postponed.
- **Nothing is random.** Actions use fixed counts, fixed spreads and fixed timing, so a level plays the same every time.
- **A refused cue is skipped and never retried.** An action can refuse when it does not fit the moment: one that needs a
  stop while the ship is moving, one already running, a partner that is gone, a gun that was shot away. The path goes on as if
  the cue was never there.
- **The warning is the family's own.** A ship shows the same lights and signs before an attack as it does anywhere else (see
  [attack warnings](attack_warnings.md)). A ship with several guns fires only the gun that the cue names.
- **Shared actions.** Any ship can be told to turn its nose to you for a number of seconds, to set its warning light, or to
  wait.

#### Dashes and charges

A dash or a charge ends the path. The ship telegraphs while it keeps flying its path, locks its direction on you, and
then flies straight along that line at the dash speed. The lock turns its light white: from then on the direction is
frozen. Later cues of that ship never fire. It leaves along the dash line.

#### Leaving

- **At the end of its path the ship is removed at once if it is out of view.** If it is still in view, it keeps flying
  straight along its last heading, at the speed of its last leg or a minimum speed if that is slower, until its whole body
  has left the view (or its centre has left the playing area).
- **A leaving ship does nothing.** No cue fires and no action runs while it leaves.
- **A ship that leaves alive is an escape.** It costs combo and it breaks a wave clear bonus (see [scoring](scoring.md)),
  except for ships that cost nothing by design.
- **The Bonus Drone is the exception**: it is removed at the end of its short path even when it is in view.

#### Jamming

The player's EMP Blast holds a route ship where it is: its movement, its turning and its route clock stop, and its running
action is cancelled. The hull stays shootable. When the window ends, the route goes on from the same point. The cancelled
attack does not come back, and the marked points that were still ahead come late by the length of the hold. The same hold applies to
every other EMP, see [jamming and EMP](jamming_and_emp.md#emp-on-enemies).

#### Difficulty

A ship on a route always plays as on Normal, whatever difficulty the player chose: its health, speed and fire rate do not
change. See [difficulty](difficulty.md).

#### Ships that are launched

Some ships carry others and launch them onto a path of their own, starting at the launcher's hatch.

- **A Carrier's drones are its escorts.** They vanish when the Carrier leaves. A layout is checked so that the Carrier's path
  lasts longer than the last drone it launches.
- **A Laser Tender's drones are not.** They stay after the Tender has gone.
- The drones carry the paths and cues that the launching cue gave them.

#### Allies, asteroids and the Bonus Drone

- **Ally Fighters fly routes too**, and fire in step with their route. When the route ends they are removed by the same
  leaving rule.
- **Asteroids fly routes and have no actions.** The fragments of a split asteroid are not route ships: they drift on their
  own and are removed when they leave the playing area.
- **The Bonus Drone is a route ship** with a very fast, very short path. It is removed when the path ends even in view (see
  [scoring](scoring.md#bonus-drones)).

#### Actions of each ship

The actions of every family, with what each does, are in its own document, linked from the
[roster](../../enemy-roster.md#assault-route-actions). Each family has its own actions. Only the dashes, the burst timing,
the ordnance tail and the shared actions are the same everywhere.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Enemy brain | A route switches the brain off; the ship acts only on cues. | [enemy behaviour](enemy_behaviour.md#ships-on-a-route) |
| Hazards | A route ship avoids nothing and feels no pull. | [hazards](hazards.md) |
| Wrecks and cover | A route ship fires its cues past cover. | [wrecks and cover](wrecks_and_cover.md) |
| EMP | An EMP holds the path, the clock and the running action. | [jamming and EMP](jamming_and_emp.md) |
| Waves and layouts | A wave spawns the ship at the start of its path; trains and mirrored twins are copies of one path. | [waves and layouts](waves_and_layouts.md) |
| Scoring | A kill pays; a ship that leaves alive is an escape. | [scoring](scoring.md) |
| Difficulty | A route ship ignores the setting. | [difficulty.md](difficulty.md) |
| Enemy projectiles | Rounds, rockets and mines are launched by the actions. | [projectiles](projectiles.md) |

## Stats

Only what the shared part owns. A value of one family's action is in its own document.

| Property | Value | Setting |
|---|---|---|
| Default path speed | 240 px/s (view pixels) | `EnemyRoute.speed` |
| Lowest speed past the end of the path | 120 px/s | `RouteFollower.min_exit_speed` |
| Turn rate of a ship facing the player | 3.0 rad/s | `RouteFollower.face_turn_rate` |
| Appears at least this far outside the view, beyond its hull (checked by the editor, not the game) | 16 px | `LayoutBudget.edge_margin` |
| Longest path an author may draw (checked, not enforced; it also holds for the path of every ship a Carrier or Laser Tender launches) | 60 s | `LayoutBudget.max_route_seconds` |
| Bonus Drone path | 4.0 s at 1120 px/s | `level_1_director.gd` |
| Delay between a Carrier's hangar door opening and the first launch | 0.8 s | `carrier_route_actions.gd` |

Paths and layouts are drawn in view pixels (1280 × 720) and are never scaled. Offsets of waves and formation slots are design
units and are scaled when a wave spawns.

## Implementation

### Owner scripts

`assault/scenes/systems/routes/`: `EnemyRoute` (the data), `RouteTimeline` (the math), `RouteFollower` (the only writer of a
route ship's position and rotation), `RouteActions` (the base of the per-family action scripts, found by the name of the
ship's root script) and `RouteDash` and `RouteBurst` (the shared dash and burst timing). How they work, how a route
is spawned and the traps are in [assault_routes.md](../../architecture/modules/assault_routes.md).

### Signals

The follower emits `route_finished` and `cue_fired`.

### Data

An `EnemyRoute` is a resource: a curve, stops, cues and facing. Layouts draw routes in the editor; code-built sections use
`WaveBuilder`. The editor checks (lint) are in [assault_levels.md](../../architecture/modules/assault_levels.md#layout-lint).

### Who uses it

Every ship, ally and asteroid that a mission spawns with a route. The first level draws all of its ships this way.

### Tests

`tests/unit/test_route_timeline.gd`, `tests/integration/test_route_follower.gd`, `test_route_cues.gd`, `test_route_spawning.gd`,
the per-family `test_route_actions_*.gd` and `test_rail_baselines.gd`; layout checks in `test_layout_lint.gd`.
