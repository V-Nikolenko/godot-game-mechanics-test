# Enemy behaviour — when enemies notice you, how long they fight and when they leave

**Status:** Implemented

A ship that thinks for itself does three things in turn: it waits, it notices you and fights, and in the end it lets you go.
How that goes depends on where you meet it. In the hub a ship idles at its post and gives up when you are far enough away; in
Assault it fights from the first moment and leaves by itself when its time is up.

**Concepts:** [attack warnings](attack_warnings.md) (the blink of noticing) · [wrecks and cover](wrecks_and_cover.md) (what
blocks sight) · [hazards](hazards.md#how-enemies-avoid-hazards) (how ships steer round dangers) · [scoring](scoring.md) (what
a ship that escapes pays) · [squads](squads.md) · [encounters](encounters.md) · [enemy routes](enemy_routes.md)

**On this page:** [Open Space](#open-space) · [Assault](#assault) · [Sight](#sight) · [Breaking contact](#breaking-contact) ·
[Ships on a route](#ships-on-a-route) · [Interactions](#interactions) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

#### Open Space

- **A ship waits at its post.** Until it has noticed you it idles round a fixed point in its own pattern, a ring, a loop or a
  figure of eight. It does not look for you beyond its notice range.
- **It notices you at a range of its own.** When you come inside the notice range it stops idling and shows a short blink
  (see [attack warnings](attack_warnings.md)). Only when that short notice time has run out does it fight. The heaviest ships
  take longer to notice than the rest.
- **It lets you go at a larger range.** Once it fights, it keeps fighting until you are beyond the let-go range, which is always
  larger than the notice range. A player who hovers near the notice range therefore never makes it flip between fighting and
  waiting. When you pass the let-go range, the ship stops and flies back to its post.
- **A ship on its way home notices you again** if you come back inside its notice range.
- **A squad fights together.** A mate that has noticed you wakes the others, and a ship keeps fighting as long as one of its
  mates still does (see [squads](squads.md)).
- **A ship finishes what it has started.** A ship that is aiming, winding up, charging or laying a run is not called home in the
  middle of it: the return waits until that attack ends.
- **There is no time limit in the hub.** A ship fights for as long as you stay inside its let-go range.
- **Ships of an encounter can be led further.** Their leash, the search at your last place, the return home and their
  regrouping are rules of [encounters](encounters.md).

#### Assault

- **No idling.** A ship that thinks for itself fights from the first moment it appears: the level has already decided that the
  fight is on. There is no notice range, no blink and no let-go range.
- **A ship has a time limit.** Counted from the moment it appears, each family may stay in the fight for a number of seconds
  only. When the time is up it stops fighting, flies away from the arena at its own exit speed and is freed once it has crossed
  the edge. It does not count as killed, only as an escape (see [scoring](scoring.md)). Without this a ship would live until it
  was shot and a stretch that waits for the arena to be cleared would never end.
- **A started attack is finished first.** Most ships do not begin an attack they could not end before their time is up, and one
  that has begun it does not break it off: the Missile Corvette finishes a warning and a salvo, the Laser Tender a launch, the Twin
  Laser Drone an attack of its pair, the Mine Layer a laying pass, the Ram Corvette its charge, the Sniper its aim. The Twin
  Laser Drone attacks once in its life. Two ships are the exception: the Support Ship leaves at once, and the Hacker Frigate
  cancels a warning it has not yet fired, though it finishes a pulse it has begun.
- **A ship cannot stay outside the arena.** Every ship of the corridor, except the Carrier and the Space Fortress, enters it
  at least at a minimum speed from above the screen. Once it has entered, its outward speed is taken away step by step beyond
  the edge: it is pushed back, and past the outer limit it can go no further. Along the edge it moves freely. When its time is
  up it is released from this and may leave.
- **The Carrier, the Dreadnought and the Space Fortress have no time limit.** They stay until they are destroyed. A ship of a
  level route has none either (see below).

#### Sight

Sight works the same in both modes. A ship that shoots from the centre of its hull needs a clear line to you; a wreck or an
asteroid in between stops it (see [wrecks and cover](wrecks_and_cover.md)). The Sniper, the Laser Tender and the Hacker Frigate
ask for it before they aim, launch or send a pulse; the Fighter, once behind cover, counts how long it has been out of your sight. A turret gun
asks the same for each of its muzzles. A route ship fires on its cue whether it can see you or not.

#### Breaking contact

Some ships back away from you when you press them. A ship that breaks contact does not flee in a straight line. It leaves at an
angle, to one side, and turns more sharply to the side when you are flying at it.

- **In both modes:** the Sniper opens the range after a shot; the Missile Corvette blends the escape into its orbit while you are
  inside its minimum range; the Support Ship blends it into following its ward while you are close; the Heavy Gunship makes one
  hard burst away when you are inside its minimum range (in Assault only when enough of its time is left); the Hacker Frigate
  breaks off inside its minimum range, in the hub with bursts, in Assault by steering along the same line without a burst and
  kept on screen.
- **In Open Space only:** the Mine Layer breaks off after laying a pass (in Assault it leaves after its one pass); the Salvage
  Drone flees from you, and it is never placed in Assault.

#### Ships on a route

A ship that flies a drawn route in a level is the exception to all of this: it has no notice range, no time limit, no
avoidance of hazards and no flying of its own. It acts only when its route tells it to (see [enemy routes](enemy_routes.md)).

### States

| State | What the ship does | It leaves it when |
|---|---|---|
| Idle (Open Space only) | Waits at its post in its own pattern. | You come inside its notice range. |
| Noticing | Blinks and stands ready. | Its notice time has run out: it fights. |
| Fighting | Runs its family's attack cycle. | In the hub: you are beyond the let-go range and nobody of its squad still fights. In Assault: its time is up. |
| Returning (Open Space only) | Flies back to its post. | It is home: idle. You come back inside its notice range: noticing. |
| Leaving (Assault only) | Flies out of the arena at its exit speed. | It is past the edge: it is freed as an escape. |

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Attack warnings | The blink of noticing is a "seen you", not a threat. | [attack_warnings.md](attack_warnings.md) |
| Hazards | A ship steers round dangers; a committed attack ignores them. | [hazards.md](hazards.md#how-enemies-avoid-hazards) |
| Wrecks and cover | A wreck blocks sight and decides who holds fire. | [wrecks_and_cover.md](wrecks_and_cover.md) |
| Scoring | A ship that leaves because its time is up is an escape, not a kill. | [scoring.md](scoring.md) |
| Squads | A squad wakes and returns together. | [squads](squads.md) |
| Encounters | Leash, search, return home and respawn of hub groups. | [encounters](encounters.md) |
| Level routes | A route ship has neither time limit nor notice. | [enemy_routes.md](enemy_routes.md#who-flies-a-route) |

## Stats

Values are those of the shipped settings. Each comes from the ship's own configuration; a comparison is the point here, so
all families are in one table. Distances are in view pixels, times in seconds.

| Family | Notice range | Let-go range | Notice time | Time limit | Exit speed |
|---|---|---|---|---|---|
| Swarm Drone | 380 | 620 | 0.35 | 5.5 | 320 |
| Razor Drone | 450 | 700 | 0.35 | 9.0 | 320 |
| Fighter | 540 | 900 | 0.35 | 6.0 | 520 |
| Gatling Interceptor | 560 | 900 | 0.35 | 7.0 | 520 |
| Sniper | 700 | 1300 | 0.35 | 9.0 | 320 |
| Bomber | 650 | 1700 | 0.35 | 8.0 | 260 |
| Ram Corvette | 600 | 1300 | 0.35 | 4.0 | 560 |
| Mine Layer | 650 | 1500 | 0.35 | 9.0 | 300 |
| Missile Corvette | 720 | 1500 | 0.35 | 7.0 | 280 |
| Support Ship | 600 | 1300 | 0.35 | 9.0 | 300 |
| Hacker Frigate, Hacker Disruptor | 760 | 1600 | 0.35 | 9.0 | 300 |
| Laser Tender | 700 | 1600 | 0.35 | 10.0 | 380 |
| Twin Laser Drone | 650 | 1500 | 0.35 | 8.0 | 420 |
| Heavy Gunship | 900 | 1500 | 0.6 | 9.0 | 300 |
| Carrier | 1100 | 1800 | 0.6 | none | – |
| Dreadnought | 1100 | 1800 | 0.8 | none | – |
| Space Fortress | 1400 | 2600 | 0.8 | none | – |

The ranges and the notice time are `perceive_radius`, `lose_radius` and `notice_time` of the family's configuration, the limit and
the speed `engage_seconds` and `exit_speed`. Not every resource writes every value; where it does not, the value is the default of
the configuration script:

| Family | Values taken from the configuration script |
|---|---|
| Sniper, Bomber | notice time, time limit, exit speed |
| Ram Corvette | notice time |
| Mine Layer | all five |

The Swarm Drone keeps a second, equal time limit for the ships at the back of its squad (`rear_engage_seconds`).

| Property | Value | Setting |
|---|---|---|
| Entry speed from above the screen | 60 px/s | `AssaultCorridorConstraint.entry_speed` |
| Width of the soft band past the edge | 120 px | `AssaultCorridorConstraint.soft_band` |
| Where a ship can go no further | 450 px past the edge | `AssaultCorridorConstraint.hard_band` |
| Push back at the outer edge | 200 px/s | `AssaultCorridorConstraint.edge_pressure` |

## Implementation

### Owner scripts

`global/enemy_ai/anchor_idle.gd` decides when a hub ship idles, notices, fights and returns. `global/enemy_ai/engagement_budget.gd`
is the time limit of an Assault ship; the brain of each family builds one and reads it. `assault/scenes/systems/assault_corridor_constraint.gd`
keeps a ship in the arena. Code description: [global_enemy_ai.md](../../architecture/modules/global_enemy_ai.md#anchoridle),
[EngagementBudget](../../architecture/modules/global_enemy_ai.md#engagementbudget) and
[Enemy AI in Assault](../../architecture/modules/assault.md#enemy-ai-in-assault--the-arenacamera-provider-and-the-corridor-constraint).

### Who uses it

Every brain of the families in the table builds its idle through `EnemyBrain.new_anchor_idle()`. Fourteen brains build an
`EngagementBudget`; the Carrier, the Space Fortress and the Dreadnought have no time limit.

### Tests

`tests/unit/test_anchor_idle.gd` (the four states, hysteresis, squads), `tests/unit/test_engagement_budget.gd` (a budget is
never active in Open Space), `tests/unit/test_assault_corridor_constraint.gd` (the bands), `tests/integration/test_enemy_dual_mode.gd`
(the same brain in both modes). The details of one ship are in its `ENEMY.md`.
