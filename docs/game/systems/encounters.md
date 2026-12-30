# Encounters — who patrols the hub, who comes for you and when they give up

**Status:** Implemented — no number on this page was play-tested.

The hub is not empty. Groups of enemies wait at posts round the sector, other groups come for you as you fly, and now and then
a lone drone passes by that you can chase. A group fights until you leave, searches for you, goes home and, in the end,
comes back. This page is about the hub only; a mission has none of it (see [waves and layouts](waves_and_layouts.md)).

**Concepts:** [enemy behaviour](enemy_behaviour.md) (how one ship notices, fights and breaks contact) ·
[squads](squads.md) (the roles and the messages inside a group) · [difficulty](difficulty.md) (what the setting changes) ·
[attack warnings](attack_warnings.md) (the blink of noticing) · [boss phases](boss_phases.md) (the three heavy patrols) ·
[hazards](hazards.md) (what a random group keeps clear of)

**On this page:** [Kinds of group](#kinds-of-group) · [How a patrol fights and gives up](#how-a-patrol-fights-and-gives-up) ·
[Ships that keep their own rules](#ships-that-keep-their-own-rules) · [Removal and respawn](#removal-and-respawn) ·
[Random groups](#random-groups) · [The threat budget](#the-threat-budget) · [Where random groups appear](#where-random-groups-appear) ·
[A broken group and its reinforcement](#a-broken-group-and-its-reinforcement) · [The Salvage Drone](#the-salvage-drone) ·
[Interactions](#interactions) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

#### Kinds of group

- **Patrols** wait at fixed posts spread round the sector, the weak ones near the hub and the heavy ones far out. A patrol
  is a lone ship, a pair, a squad or a mixed group. The table of patrols is under [Stats](#patrols).
- **Random groups** are made up while you fly. They come out of sight and head for you. The table is under
  [Stats](#table-of-random-groups).
- **The Salvage Drone** is a lone visitor that is not a fight at all. See [The Salvage Drone](#the-salvage-drone).
- **Ships launched by a member** (the drones of a Carrier, the escorts of a Space Fortress or a Dreadnought, the twin drones of a
  Laser Tender) belong to the group of the ship that launched them and follow its rules.
- **Not groups:** the turrets, the generator, the power source and the fence of the derelict site, and the two jamming towers
  are placed by hand in the hub. They never respawn and are never removed.

#### How a patrol fights and gives up

- **A patrol idles round its post until you come within the sight range of one of its ships.** The range is measured from
  the ship, not from the post. The ship then shows a short blink before it fights (see [attack warnings](attack_warnings.md));
  the heavier the ship, the longer the blink.
- **A group notices together.** When one ship notices you, the calm ones of the group notice you too, wherever they are. The
  two Twin-Laser Drones are the exception: a pair acts together and keeps its own rules.
- **A patrol fights until you pass its let-go range.** It then chases you for a moment longer, searches the place where it saw
  you last for a while and flies home. If you come back into sight during the search, it fights again after half the usual blink.
- **A patrol does not chase or search near the hub.** While you are close to the hub's centre, a ship that has lost you goes
  straight home.
- **A patrol cannot be pulled far from its post.** A ship that is led beyond its leash breaks off, and the whole group goes
  home with it. Nobody in the group notices you again until every ship is home.
- **A hit brings a searching or returning group back.** Ships that are searching or going home turn and fight again, but only
  those that are well inside their leash; one that is being driven home from the edge is not pulled out again. A hit on
  one ship of a group counts for all of them.
- **A patrol that has not noticed you does not react to being shot.** A hit from beyond its sight range does not wake it, and
  a ship that is already blinking does not react either.

> **Undecided:** whether a hit should wake a patrol that has not noticed you.

#### Ships that keep their own rules

The Carrier, the Space Fortress, the Dreadnought and the Twin-Laser Drones keep their own rules in every group they belong to.
They have no leash, no chase and no search. The Carrier, the Space Fortress and the Twin-Laser Drones go home the moment
you pass the let-go range. The Dreadnought keeps hunting for a few seconds after that: it goes home only when you have
stayed beyond its let-go range for that long, or when it has been led beyond its own hunt radius from its post (its values are on
[its page](../../../assault/scenes/enemies/dreadnought/ENEMY.md#stats)). A hit does not bring any of them
back, and a hit on a mate does not count for them. A mate that notices you still wakes the Carrier, the Space Fortress and
the Dreadnought; the pair of Twin-Laser Drones is never woken that way (see [boss phases](boss_phases.md)).

#### Removal and respawn

- **An enemy leaves the hub only by dying,** by the Salvage Drone's own warp-out, or when a random group is cleaned up (see
  below). Nothing is removed because it left the screen, or because it is far from you. Mines, wrecks and shots in flight stay
  when their ship is gone.
- **A destroyed patrol comes back after a long wait.** It comes back at the same post, with the same ships, but only
  while you are far from that post and there is room for its ships among those already out.
- **The three heavy patrols stay gone.** A destroyed Carrier, Space Fortress or Dreadnought does not come back until the hub
  is loaded again.
- **Nothing is saved.** Leaving the hub and coming back gives every patrol again, and no random group is remembered.

#### Random groups

- **They come while you are away from the planets.** None comes while you are close to the hub's centre or beyond the edge of the
  sector.
- **They come on a clock.** The first one comes some time after the hub loads. After each arrival the next one waits a random
  while. A try that is refused is repeated soon, and clearing any group, a patrol too, gives a longer quiet.
- **The group is rolled from a table by weight.** Some are common, some rare; the table is under [Stats](#table-of-random-groups).
  A refusal because there was no place to put the group repeats the same group; any other refusal rolls again.
- **Only a few at a time.** The hub holds at most a couple of random groups, a limit of ships in them and a limit on all ships
  owned by groups, patrols included. There is also a limit for some heavy ships among them: Carrier, Heavy Gunship, Sniper
  and Mine Layer.
- **They come for you.** Every member starts out heading for you. A member that never gets within its let-go range stops
  coming after a while and then follows the ordinary rules of a patrol: it chases for a moment, searches and goes home.
- **They are not leashed to a post but to where they came from.** A random group's leash is wide enough to cover the place
  where it appeared and the place where you fight it.
- **They leave when you leave them.** When you are far from the group's post, none of its ships fights, every ship is far from
  you and none was hit, the group is removed after a while. Anything else starts the wait again.

#### The threat budget

Every ship has a threat cost (see the table under [Stats](#threat-costs)). A new random group comes only if the cost of everything
that fights you, plus every random group that is already out, plus the newcomer, stays within the budget. A patrol that has
not noticed you costs nothing. A ship that dies stops counting.

- **A big fight keeps the hub quiet.** While the Space Fortress or the Dreadnought fights you, on Normal nothing joins them.
- **The budget depends on the difficulty.** So do the time to the first group and the time between groups; see
  [Stats](#by-difficulty). On Easy the budget is too small for the heaviest groups: they never come. The patrols are there at every level.
- **A group that is turned down is not paid for.** A refusal changes nothing.

#### Where random groups appear

- **Out of your sight.** A group's anchor lies ahead of you, as its table row says, at a distance beyond the view. The place is
  always asked for as a direction and a distance from you, never as a place on the screen.
- **On open ground.** The place is clear of the planets, the pickups, the hazards and the posts of other groups. If the
  asked place is blocked, the game tries nearby places and then other directions round you.
- **Some gather at the derelict site.** The Convoy and the Carrier escort gather near the derelict site when you are close to it,
  and otherwise ahead of you.
- **Members spread round the anchor** in the way their row says; where nothing is said, round it in a full circle.

#### A broken group and its reinforcement

When the formation of a group breaks (see [squads](squads.md#when-a-group-breaks)), the survivors pull together for a
moment and then attack again. One group has a reinforcement: when the Strike Group breaks, the hub calls one Carrier, once. The
Carrier appears ahead of you out of sight and already fights, and it joins the group, so what it launches belongs to the group
too. The call is made at once and repeated for a while if it is refused; after that it is given up. It needs room in a budget
that is a little bigger than the usual one. On Easy it never comes, because the Strike Group itself never comes.

#### The Salvage Drone

Now and then a Salvage Drone appears ahead of you. It is not a fight: it never appears while any group fights you, it costs
nothing in the budget and never makes the hub louder. If you do not notice it, it is gone after a while. Its own
behaviour and its reward are in its [ENEMY.md](../../../assault/scenes/enemies/salvage_drone/ENEMY.md).

### States

A group is in one of these states.

| State | What it means | It leaves it when |
|---|---|---|
| Active | At least one ship lives and the group has not been cleared. | Every ship that counts as a fight is destroyed: cleared. |
| Cleared | Nothing of the group is left to fight. A patrol waits for its respawn. | A patrol: its wait is over and it returns. A random group: it no longer counts as a group at once. |
| Cleaned up | A random group that you left was removed. | – |
| Ended | The Salvage Drone is gone. | – |

The state of one ship (idling, blinking, fighting, searching, going home) is in [enemy behaviour](enemy_behaviour.md#states).

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Enemy behaviour | A group uses each ship's own notice, fight and let-go ranges; the group adds the leash, the search and the respawn. | [enemy_behaviour.md](enemy_behaviour.md) |
| Squads | A group is one squad channel; it breaks and regroups there. | [squads.md](squads.md) |
| Difficulty | The budget, the first group, the pause between groups and the reinforcement allowance change with the level. | [difficulty.md](difficulty.md) |
| Hazards | A random group is never placed in a hazard; you can lead a patrol that chases you into one. | [hazards.md](hazards.md) |
| Boss phases | The Carrier, the Space Fortress and the Dreadnought patrol the hub; their escorts join their group. | [boss_phases.md](boss_phases.md) |
| Attack warnings | The blink of noticing is the first thing you see of a group. | [attack_warnings.md](attack_warnings.md) |
| Assault | Nothing of this exists in a mission. | [waves_and_layouts.md](waves_and_layouts.md) |

### What is saved

Nothing. Which patrols are destroyed, what is cleared and what a random group did is lost when you leave the hub.

## Stats

Distances are in view pixels (hub pixels), times in seconds. Nothing here was play-tested.

### Patrols

Distance and bearing place the post from the hub's centre. *Sees* is the ship's sight range and *loses* its let-go range, both measured
from the ship. *Leash* is measured from the post. "Own rules" means the group has no leash (see
[Ships that keep their own rules](#ships-that-keep-their-own-rules)). *Threat* is the cost of the whole group.

| Id | Who | Distance, bearing | Sees / loses | Leash | Threat | Returns after |
|---|---|---|---|---|---|---|
| `swarm` | 4 Swarm Drones | 1300, 90° | 380 / 620 | 1800 | 4 | 150 |
| `razor` | Razor Drone | 1300, 270° | 450 / 700 | 1800 | 2 | 150 |
| `fighters` | 2 Fighters | 1500, 180° | 540 / 900 | 1800 | 4 | 150 |
| `gatlings` | 2 Gatling Interceptors | 1500, 0° | 560 / 900 | 1800 | 6 | 150 |
| `sniper` | Sniper | 1700, 135° | 700 / 1300 | 2100 | 4 | 150 |
| `bomber` | Bomber | 1700, 45° | 650 / 1700 | 2500 | 4 | 150 |
| `ram_support` | Ram Corvette, Support Ship | 1700, 225° | 600 / 1300 | 2100 | 7 | 150 |
| `missile_corvette` | Missile Corvette | 1900, 315° | 720 / 1500 | 2300 | 5 | 150 |
| `mine_layer` | Mine Layer | 2600, −22.5° | 650 / 1500 | 2300 | 5 | 150 |
| `laser_tender` | Laser Tender | 2600, 112.5° | 700 / 1600 | 2400 | 4 | 150 |
| `twin_pair` | 2 Twin-Laser Drones | 2600, −157.5° | 650 / 1500 | own rules | 6 | 150 |
| `hacker` | Hacker Frigate | 2600, 67.5° | 760 / 1600 | 2400 | 6 | 150 |
| `heavy_gunship` | Heavy Gunship | 2600, 157.5° | 900 / 1500 | 2300 | 10 | 150 |
| `carrier` | Carrier | 3400, −112.5° | 1100 / 1800 | own rules | 16 | never |
| `space_fortress` | Space Fortress | 4200, −45° | 1400 / 2600 | own rules | 30 | never |
| `dreadnought` | Dreadnought | 4800, 135° | 1100 / 1800 | own rules | 30 | never |

A patrol's leash is the largest let-go range of its ships (not counting the ones with their own rules) plus 800, but at least
1800 and at most 3000.

### Table of random groups

*Weight* is the share of the roll (the weights add up to 13.25). *Where* is the direction and distance of the group's anchor from
you; members are placed round the anchor unless the row says otherwise. *On Easy* is whether the budget of the level lets it
come at all.

| Id | Who | Weight | Threat | Where | On Easy |
|---|---|---|---|---|---|
| `scout` | 2 Swarm Drones, Razor Drone | 4 | 4 | ahead 1400 | yes |
| `sniper_ambush` | Sniper behind you at 1400, Fighters left and right of you at 1300, Mine Layer on the anchor | 2 | 13 | ahead 1300 | yes |
| `heavy_patrol` | Heavy Gunship, Missile Corvette, 2 Fighters | 2 | 19 | ahead 1600 | yes |
| `convoy` | Carrier, 2 Fighters, Support Ship, 2 Swarm Drones | 1 | 25 | near the derelict site, else ahead; 1300 | no |
| `swarm_sniper` | 3 Swarm Drones, Sniper behind you at 1400 | 0.5 | 7 | ahead 1400 | yes |
| `bomber_fighters` | Bomber, 2 Fighters | 0.5 | 8 | ahead 1400 | yes |
| `support_ram` | Ram Corvette, Support Ship | 0.5 | 7 | ahead 1400 | yes |
| `carrier_sniper` | Carrier, Sniper behind you at 1400 | 0.5 | 20 | ahead 1600 | yes |
| `gunship_swarm` | Heavy Gunship, 3 Swarm Drones | 0.5 | 13 | ahead 1600 | yes |
| `corvette_fighters` | Missile Corvette, 2 Fighters | 0.5 | 9 | ahead 1400 | yes |
| `carrier_escort` | Carrier, Support Ship, 3 Swarm Drones | 0.5 | 22 | near the derelict site, else ahead; 1300 | no |
| `strike_group` | 3 Swarm Drones, 2 Fighters, Bomber, Sniper behind you at 1400, Missile Corvette, Razor Drone, Support Ship | 0.25 | 25 | ahead 1400 | no |
| `carrier_missiles` | Carrier, Missile Corvette beside it | 0.5 | 21 | ahead 1600 | no |

The first four groups together are about 67.9 % of the rolls. The Strike Group's reinforcement is one Carrier (threat 16); it is never rolled.

### Threat costs

The cost of a ship is the `threat_cost` of its configuration. A group costs the sum of its living ships.

| Cost | Ships |
|---|---|
| 0 | Bonus Drone, Salvage Drone |
| 1 | Swarm Drone, Power Source |
| 2 | Razor Drone, Fighter, Laser Emitter, Shield Generator |
| 3 | Gatling Interceptor, Support Ship, Twin-Laser Drone, Defense Turret, Pulsed Jammer, Jamming Structure |
| 4 | Bomber, Sniper, Ram Corvette, Laser Tender |
| 5 | Missile Corvette, Mine Layer, Sector Jammer |
| 6 | Hacker Frigate, Heavy Emplacement |
| 7 | Hacker Disruptor |
| 10 | Heavy Gunship |
| 16 | Carrier |
| 30 | Space Fortress, Dreadnought |

### By difficulty

These are the only numbers per difficulty of the hub. The Normal values are the settings of the director; the others are its
Normal value times the factor of the level.

| | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| Factor on the budget and the reinforcement allowance | 0.67 | 1 | 1.25 | 1.5 |
| Threat budget | 20 | 30 | 38 | 45 |
| Extra room for the reinforcement | 11 | 16 | 20 | 24 |
| First random group after the hub loads | 60 | 45 | 40 | 35 |
| Time to the next group, factor on the draw of 90–150 | 1.3 | 1 | 0.85 | 0.75 |

The pause before a ship answers a message and the number of ships that answer one mark change with the level too; those two
are in [squads](squads.md#stats). The caps on groups, ships and heavy types, the retry time, the quiet after a clear, the search, the leashes, the cleanup and the Salvage
Drone are the same at every level. A setting changed in the hub reaches the next budget check, the next pause and the next group's
channel; a group already out keeps its own.

### Limits and times

| Property | Value | Setting |
|---|---|---|
| Random groups come only farther from the hub centre than | 2000 | `EncounterDirector.safe_radius` |
| … and not farther than | 6000 | `EncounterDirector.sector_radius` |
| Random groups at once | 2 | `max_dynamic_encounters` |
| Ships in random groups at once | 12 | `max_dynamic_members` |
| Ships owned by groups at once, patrols included | 48 | `max_owned_members` |
| Live Carriers, Heavy Gunships, Snipers, Mine Layers in random groups | 1, 1, 2, 1 | `EncounterCatalog.TYPE_CAPS` |
| Budget at Normal | 30 | `difficulty_budget` |
| First random group | 45 | `EncounterDirector.FIRST_DYNAMIC_SECONDS` |
| Time to the next one after an arrival | 90–150 | `DYNAMIC_INTERVAL_MIN`, `DYNAMIC_INTERVAL_MAX` |
| Retry after a refusal | 5 | `RETRY_SECONDS` |
| Least quiet after a group is cleared | 40 | `RELAX_SECONDS` |
| Closest a group's anchor may lie to you | 1200 | `view_floor` |
| Farthest a group's anchor may lie from you | 2000 | `PlacementContext.anchor_max_player_distance` |
| Room kept clear of another group's post | 1200 | `PlacementContext.encounter_separation` |
| Room kept clear round a hazard | 200 | `PlacementContext.hazard_pad` |
| The derelict site gathers a group when you are within | 2500 | `PlacementContext.objective_max_player_distance` |
| A member that never gets within its let-go range stops coming after | 20 | `AnchorIdle.INBOUND_MAX_SECONDS` |
| Chase after passing the let-go range | 2 | `EncounterCatalog.TRACK_GRACE` |
| Search at the last known place | 5 | `EncounterCatalog.SEARCH_SECONDS` |
| No chase or search inside this distance of the hub centre | 1000 | `EncounterCatalog.NO_SEARCH_RADIUS` |
| Share of the usual blink after coming back into sight | 0.5 | `EncounterCatalog.REENGAGE_NOTICE_FACTOR` |
| A hit brings a returning ship back inside this share of its leash | 0.75 | `AnchorIdle.DAMAGE_REENGAGE_LEASH_FRACTION` |
| A random group's leash | the larger of the usual leash, the farthest spawn point + 800 and the distance from the anchor to you + the largest let-go range + 300; at most 4500 | `Encounter.leash_for_placement()` |
| Wait before a destroyed patrol comes back | 150 | `EncounterCatalog.AMBIENT_RESPAWN_SECONDS` |
| … only while you are farther from its post than its reach plus | 1200 | `view_floor` |
| A group you left is cleaned up after | 30 | `cleanup_seconds` |
| Reinforcement: given up after | 30 | `REINFORCEMENT_WINDOW` |
| Reinforcement: where it appears | on your course, 1300, at most 1600 | `EncounterCatalog.CARRIER_REINFORCE_*` |
| Salvage Drone: time between two | 120–200 | `SALVAGE_INTERVAL_MIN`, `SALVAGE_INTERVAL_MAX` |
| Salvage Drone: retry after a refusal | 10 | `SALVAGE_RETRY_SECONDS` |
| Salvage Drone: appears ahead of you at | 1250 | `EncounterCatalog.SALVAGE_ANCHOR_DISTANCE` |
| Salvage Drone: unnoticed, it is cleaned up after | 90 plus 10 | `event_life`, `event_cleanup_seconds` |

A group's *reach* is the largest idle range plus sight range of its ships.

## Implementation

### Owner scripts

`open_space/systems/encounters/encounter_director.gd` spawns, paces, cleans up and respawns; `encounter.gd` is one group;
`encounter_catalog.gd` holds the tables of patrols, random groups and the Salvage event and the rules of tethers and leashes;
`spawn_placement.gd` and `placement_context.gd` place a group; `global/enemy_ai/anchor_idle.gd` and `encounter_tether.gd` run a
ship's lifecycle. The hub scene `open_space/scenes/levels/sector_hub.gd` builds the director and sets the posts. Code
description: [open_space.md](../../architecture/modules/open_space.md#where-groups-appear), [the encounter director](../../architecture/modules/open_space.md#the-encounter-director)
and [cleanup and respawn](../../architecture/modules/open_space.md#cleanup-and-respawn). Placing a site or a new patrol in the hub: [placed sites](../../architecture/modules/open_space.md#placed-sites) and [adding something to the hub](../../architecture/modules/open_space.md#adding-something-to-the-hub).

### Signals

The director listens to `EventBus.enemy_spawned_orphan` and `EventBus.boss_escort_spawned` to take ships that a member launched
into its group.

### Data

`ShipConfig.threat_cost`, `perceive_radius`, `lose_radius` and `notice_time` of each ship's configuration. Nothing is saved.

### Who uses it

`SectorHub` only. The director does nothing while an `ArenaCamera` is in the tree, that is, in Assault.

### Tests

`tests/integration/test_encounter_director.gd` (the patrols), `test_encounter_dynamic.gd` (the tables, the refusals, the pacing,
the seeds), `test_encounter_cleanup.gd`, `test_encounter_children.gd`, `test_encounter_reinforcement.gd`, `test_escort_bait.gd`,
`test_difficulty_director.gd`, `test_threat_cost.gd` (the costs), `test_salvage_drone.gd`, `test_open_space_no_camera_despawn.gd`
(nothing is removed by the camera), `test_encounter_lifecycle_brains.gd`, `tests/unit/test_encounter.gd`, `test_encounter_tether.gd`,
`test_anchor_idle.gd`, `test_spawn_placement.gd`, and `test_sector_hub_patrol.gd` (the hub's clearance check). The replay of a whole
Strike Group is in [tests/README.md](../../../tests/README.md#the-strike-group-replay).

## Proposals

None.
