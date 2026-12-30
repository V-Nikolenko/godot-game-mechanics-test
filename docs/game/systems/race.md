# Race — a sprint to the finish line against rival ships

**Status:** Implemented — cannot be opened from the hub

The race is a mode of its own inside Assault: you and a field of rival ships fly the same long track, and the first across
the line wins. You steer sideways, brake to time the lasers, and hit boost pads to go faster. There is no score and no
stars, and one touch of a wall, a rock or a burning laser ends your run.

**Concepts:** [health and armour](health_and_armour.md#racers) (how a racer takes a hit) ·
[hazards](hazards.md) (the hazards of the open game, which the race does not share) ·
[difficulty](difficulty.md) (what the setting leaves alone) · [scoring](scoring.md) (what the race does not give) ·
[Racers](../../game-reference.md#racers) (the rivals) · [Race hazards and boost pads](../../../assault/scenes/race/track/RACE_HAZARDS.md)
(the pieces of the track)

**On this page:** [Start and goal](#start-and-goal) · [Flying and steering](#flying-and-steering) ·
[Top speed](#top-speed) · [The brake](#the-brake) · [Boost pads](#boost-pads) · [What hurts](#what-hurts) ·
[What destroys a ship at once](#what-destroys-a-ship-at-once) · [Lasers](#lasers) · [Trapped pads](#trapped-pads) ·
[What the rivals do](#what-the-rivals-do) · [Places](#places) · [How the race ends](#how-the-race-ends) ·
[What the race does not do](#what-the-race-does-not-do) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

#### Start and goal

The race begins the moment the level loads: there is no countdown, and every ship starts at the same distance along the
track. The track is one straight road of fixed length. A marker placed at its far end sets that length, so moving the marker
changes the race. Distance is measured in pixels of track.

Boost pads, walls, a rock and lasers stand along the way. The two sides of the track are walls, and so are the stands at the
start and at the finish.

The race cannot be opened from the hub today. The mission that offers it is listed at Fortuna Space Station, but its scene
path points to a file on one computer, so the game cannot load it (see [Known problems](../../game-structure.md#known-problems)).

#### Flying and steering

You always fly forward: you do not control how far along the track you are, only how fast you go. Your ship steers sideways
as in any Assault mission, and it can also drift a little further up or down the screen, within a band round a fixed rest line. That drift is only for dodging and aiming. It never changes your place in the race.

#### Top speed

Your speed comes from a **top speed** that moves in three ways:

- It starts low. Every boost pad raises it, up to a ceiling.
- It falls back by itself, slowly, down to the starting value and no lower. It does not fall for a short time after a pad.
- A hit that hurts you takes a fixed amount off it, never below the starting value.

For you, a hit counts only when it takes hull. A hit that your shield swallows costs no speed. For a rival it counts when the
hit arrives, even if its shield takes it.

The track moves past at your top speed times your throttle, and a pad adds a leap on top. The rival ships follow the same
rules, each with its own ceiling and its own rate of falling ([the racers](../../game-reference.md#racers)).

#### The brake

Hold Shift to brake: your forward speed drops to a fraction of your top speed until you let go. The brake does not touch the
top speed itself, so it never costs you what the pads gave you. It is for timing a laser. A brake does not weaken the leap of
a pad, and while you brake you fall behind in the standings.

#### Boost pads

A pad is a strip between two side frames. Crossing its middle:

- raises your top speed,
- keeps the top speed from falling for a short time,
- and leaps you forward a long way at once. The track and the background rush past during the leap, and the camera
  pulls back for a moment.

A pad serves one ship at a time: after it works for one ship it is dead for **every** ship for a short while.

The two frames beside the strip hurt a ship that clips them: they cost hull and push the ship sideways. A ship inside the
strip is safe from them. Each pad's frames hit a ship only so often.

A pad does nothing until it has nearly scrolled into view. That holds for the rivals too: a rival that is a screen or more
ahead of you cannot use a pad or clip its frames.

> **Undecided:** whether a pad should serve a ship that is far ahead of you. The pad skips its work while it is off the top
> of the screen, and its own comment says no ship is near it then (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### What hurts

Things that cost hull, and so speed, but do not end the run:

- **The side walls and the stands** at the start and the finish. A touch costs hull and knocks the ship sideways. A ship
  cannot touch the same wall again at once. The player is also stopped by the wall, and a rival is not.
- **The frames of a pad**, as above.
- **Two ships that touch.** Both take a small amount of hull and are pushed apart. The same two ships cannot hit each other
  again at once.
- **Rival fire and mines.** Several rivals shoot, and Bogomol leaves mines on the track. Each one is described in its own
  document under [the racers](../../game-reference.md#racers).

Every such hit goes through shield and hull in the usual order of a racer: a shield charge first, then the hull
([health and armour](health_and_armour.md#racers)). If the hull runs out, the ship is destroyed.

#### What destroys a ship at once

A wall, a rock or a laser that is burning destroys **any** ship that touches it, shield or not. This is an obstacle, not
a hit, so a shield does not help.

- **A wall or a rock** is lethal until it is broken. Rockets break both. Bullets do not.
- **A laser** cannot be broken by anything.
- **A rival that is destroyed is out of the race.** Everyone behind it moves up a place.
- **You** are destroyed too: see [How the race ends](#how-the-race-ends).

A wall never fills the whole track: a gap always remains on one side or the other. A rock is small. Both can be flown
round.

#### Lasers

A laser goes round in stages: a warning line, a charge, the burning beam, a dissolve and then a dark gap. Then it starts
again. The beam is lethal only while it is burning, and **only the dark gap is safe to cross**: the rivals wait for it, and
so should you.

There are two kinds, set by which way the laser lies:

- **A horizontal laser** stretches across the whole track. You cannot fly round it. You wait in front of it and cross in the
  dark gap, which is what the brake is for.
- **A vertical laser** is a band along one stretch of the track. You steer round it, like a wall.

#### Trapped pads

A pad with a wall or a rock a short way ahead of it in the same lane is a **trap**: the leap carries you straight into the
obstacle. You can break the obstacle with a rocket before you cross, or skip the pad. The rivals refuse a trapped pad and
fly past it. Lasers do not make a pad a trap, because they pulse.

#### What the rivals do

The rivals follow the rules above like you do: they take the pads, they pay for hits in speed, and a hazard destroys them.
What each does besides is in its own document. They also look after themselves:

- they steer round a wall, a rock or a vertical laser that is coming up in their lane,
- they stop in front of a horizontal laser until its dark gap, and go through it,
- they skip trapped pads.

#### Places

Your place is your distance along the track against the others', best first. The screen lists everybody live as "YOU" and
"CPU" and shows your top speed on a bar. The list stops updating when the race is over.

#### How the race ends

**The race ends when you cross the finish line.** Your place is the number of rivals already across, plus one, and any
place counts as finishing: the screen shows "FINISH!" and your place. The rivals that have not crossed yet keep going, but
they no longer change the result. A rival that was destroyed does not count.

**If you are destroyed**, the screen shows "DESTROYED, Restarting…" and a short time later the whole race starts again from
the beginning, with every rival and every pad as new. You are destroyed by a lethal obstacle or by losing your last hull.

> **Undecided:** after "FINISH!" nothing happens. There is no way back to the hub, and the race has no pause menu. Whether
> the race should lead somewhere is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

> **Undecided:** losing your last hull in a race also opens the GAME OVER screen of Assault and pauses the game, on top of
> "Restarting…". The restart then runs behind it, still paused. This was found by reading the code, not by playing it. Which
> of the two should happen is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

> **Undecided:** the mission text says "Win race against other racers", but any place counts as finishing. Whether the place
> should matter is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### What the race does not do

- It gives **no score and no stars**, and it completes nothing. The result screen of a mission never appears.
- It does not use the [difficulty setting](difficulty.md): the race is the same on every level.
- It has no waves and no mission director. Its walls, rocks and lasers are its own, though the laser is the Assault laser
  run in a looping mode.

### States

A race is **running**, **finished** (you crossed the line) or **failed** (you were destroyed). A failed race starts over and
is running again. Nothing leaves a finished race.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Health and shields | Racers take a charge, then the hull; a lethal obstacle skips both | [health and armour](health_and_armour.md#racers) |
| Hazards of the open game | The race has its own walls and rocks. Its laser is the Assault laser run on a loop | [hazards](hazards.md) |
| Projectiles | Rockets break walls and rocks. Nothing breaks a laser | [projectiles](projectiles.md) |
| Difficulty | Nothing in the race reads it | [difficulty](difficulty.md) |
| Scoring and stars | The race gives none | [scoring](scoring.md) |
| The rival ships | Each has its own document | [Racers](../../game-reference.md#racers) |
| Track pieces | Walls, rocks, lasers and pads | [RACE_HAZARDS.md](../../../assault/scenes/race/track/RACE_HAZARDS.md) |
| Mission select | The race is offered at Fortuna Space Station, and cannot be started | [open_space.md](../../architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |

### What is saved

Nothing. A race has no score, no stars and no stored result. (Its mission resource carries a number that First Cup shares with
Edelia's Orbit: see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong).)

## Stats

Values the race itself owns. A rival's own values are in its `RACER.md`; a track piece's are in
[RACE_HAZARDS.md](../../../assault/scenes/race/track/RACE_HAZARDS.md). The player's top-speed values are the defaults of the
participant, because the player's is made in code.

| Property | Value | Setting |
|---|---|---|
| Race length | 18,000 units, set by the finish marker at that distance | `Finish` node's position, copied to `track_length` |
| Starting top speed (the floor) | 220 | `base_top_speed` |
| Top speed ceiling | 600 | `max_top_speed` |
| Top speed from one pad | +70 | `panel_gain` |
| Top speed fall | 22 per second, none for 1.5 s after a pad | `decay_per_sec`, `grace_after_panel` |
| Top speed lost per hit | 90 | `loss_per_hit` |
| Leap of a pad | 650 units, at 2,600 units per second | `panel_lunge`, a literal in `race_participant.gd` |
| Brake | 0.3 of the speed while Shift is held | `brake_throttle` |
| Your drift on the screen | 280 px above the rest line, 160 px below | `band_ahead`, `band_behind` |
| Side walls and stands | 15 hull, a push, at most one hit per 0.6 s per ship | `wall_damage`, `wall_ai_push`, `hit_cooldown` |
| Ships that touch | 36 px apart: 10 hull each, at most once per 0.8 s per pair | `BUMP_RADIUS`, `BUMP_DAMAGE`, `BUMP_COOLDOWN` |
| Lethal contact | the obstacle's box grown by 6 px | `CONTACT_MARGIN` |
| Restart after you are destroyed | 2 s | a literal in `race_level_config.gd` |
| Laser stages | warning 1.1 s, charge, burning 1.2 s, dissolve, dark 1.8 s | `warn_duration`, `active_duration`, `off_duration` of `race_laser.tscn` |
| Laser beam length | 8 tiles of 128 px, 1,024 px | `segment_count` of `race_laser.tscn` |
| A pad is a trap if the obstacle is | up to 650 units ahead, within 150 px of its lane | `panel_lunge`, `_TRAP_LANE_TOL` in `sensors.gd` |
| Placed on the one track | 15 pads (one trapped), 3 walls, 1 rock, 1 horizontal and 1 vertical laser | `race_level_1.tscn` |

## Implementation

### Owner scripts

All in `assault/scenes/race/`. `core/race_director.gd` (the list of ships, the standings, the finish and the failure),
`core/race_participant.gd` (the top speed and the distance of one ship), `core/race_world.gd` (scrolls the track),
`core/hazard_system.gd` (lethal contact), `core/wall_barrier.gd` and `core/wall_impact.gd` (walls), `race_level_config.gd`
(wires the level, collisions between ships, the restart), `player_race_controller.gd` (the band, the brake) and `ui/`
(the standings and the speed streaks). How the code works: [assault.md → Race sub-mode](../../architecture/modules/assault.md#race-sub-mode).

### Signals

`RaceDirector` emits `standings_changed`, `race_finished` and `race_failed`; the race screen listens to all three, and
`race_failed` is also heard by the level's wiring, which reloads the scene.

### Data

The one track is `assault/scenes/levels/race/race_level_1.tscn`. The mission is
`open_space/scenes/mission_data/space_stations/fortuna_station/fortuna_station_01_race_mission_first_cup.tres`.

### Who uses it

The six rivals (`assault/scenes/race/racers/`), the pieces in `assault/scenes/race/track/`, and the player's ship, which gets
its race parts when the level starts.

### Tests

**No test covers a race rule.** Three suites touch the race without checking it: `test_project_load_integrity.gd` loads its
scenes, `test_explosion_effect_placement.gd` places the blast of a racer, a wall and a rock, and `test_signal_emit_arity.gd`
reads its signals.

### Traps

- A pad's `disabled_duration` must stay longer than its `retrigger_cooldown`, or a ship can be held back while another is
  not. See [RACE_HAZARDS.md](../../../assault/scenes/race/track/RACE_HAZARDS.md#dashpanel--boost-pad).
- The comment on `cruise_factor` in `race_participant.gd` says the player ignores it. The player does not: the brake sets it
  (see [discrepancies](../../discrepancies.md#the-document-is-wrong)).
