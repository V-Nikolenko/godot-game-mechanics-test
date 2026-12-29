# Squads and messages — how groups share roles and tell each other what happened

**Status:** Implemented

Ships that fight as a group do not all do the same thing: one leads, two flank and the rest wait behind. In the hub the members of one
encounter also tell each other what has happened, and a few of them change what they do because of it. Nothing here asks anything
of you except that a group is cleverer than the same ships one by one.

**Concepts:** [enemy behaviour](enemy_behaviour.md) (a squad wakes and returns together) · [attack warnings](attack_warnings.md) (the
lights that tell you a lead has begun) · [waves and level layouts](waves_and_layouts.md) (where a formation is placed) · [boss phases](boss_phases.md)
(escorts and the Carrier's hangars) · [encounters](encounters.md) (who patrols, who comes for you, the reinforcement)

**On this page:** [Roles](#roles) · [The attack window](#the-attack-window) · [A formation is only a place to start](#a-formation-is-only-a-place-to-start) ·
[Messages](#messages) · [What each message does](#what-each-message-does) · [When a group breaks](#when-a-group-breaks) ·
[Waiting as a group](#waiting-as-a-group) · [Interactions](#interactions) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

#### Roles

- **A group is ships of one family.** Swarm Drones, Fighters and Gatling Interceptors fight as squads. A ship alone is a squad of one
  and leads itself. A ship that flies a drawn route in a level is on no board: a route takes it off the board, so ships that fly
  a route fight alone.
- **The ship nearest to you leads.** The next two nearest are the flanks, one on each side of you. Every other ship is at the
  back. The order is worked out at the moments listed next, not every frame: a ship that merely flies closer does not take the lead from the one that has it.
- **Roles are worked out again** every time a ship joins, leaves or dies, and when a lead hands its place on after its attack.
  After any death a ship can find that it has a new role and a new place to go to.
- **Swarm Drones and Fighters attack only as the lead or a flank.** A Swarm Drone at the back circles on a ring round you and never
  attacks. A Fighter at the back flies dry passes on a lane of its own and fires nothing, so at most three Fighters ever shoot at
  once. A Fighter that falls back to the rear in the middle of a run stops firing at once. A Gatling Interceptor has no such rule:
  at the back it keeps firing its own windows (nothing places three or more Gatlings in one squad today).
- **Gatling Interceptors cross their streams.** The lead opens the window; a flank that is close enough to you joins it, comes from
  the same side as the lead and aims at the same point, so the other side is left open. A Gatling at the back never joins the
  crossing.
- **Two attackers do not take the same side of you.** The sectors round you are handed out one at a time. When all are taken, the
  one asked for is shared.
- **A Support Ship picks a ward that no other Support Ship has.** This is the ship's own rule: see its [document](../../../assault/scenes/enemies/support_ship/ENEMY.md).

#### The attack window

The lead decides when the group attacks. While the lead is in the committed part of its attack, its attack window is open and the
flanks begin their own wind-ups; each flank answers a window once. When the lead is replaced, the window closes at once and the
point the pair was aiming at is dropped, so a new lead starts clean. Each family times its window in its own way
(see [Fighter](../../../assault/scenes/enemies/fighter/ENEMY.md), [Swarm Drone](../../../assault/scenes/enemies/swarm_drone/ENEMY.md),
[Gatling Interceptor](../../../assault/scenes/enemies/gatling_interceptor/ENEMY.md)).

#### A formation is only a place to start

A level lays ships out in a V, a W, a wedge, a line, a diagonal or a cluster. That decides only where and when they appear. As soon
as they fly, their roles come from who was nearest to you when the roles were last worked out, and the layout is forgotten.

#### Messages

Messages exist only in the hub, between the ships of one encounter. In Assault, and for a ship placed by hand in a scene, there is
no message channel and every ship acts as it would alone.

- **A message is a fact, never an order.** "A ship has locked on" is a fact. Nobody is told what to do about it.
- **A message is heard one frame late, and never by the ship that sent it.**
- **A message lives for a short time.** After that it is gone. How long depends on the kind.
- **A ship that joins late hears nothing of the past.** A reinforcement or a drone that comes out of a hangar does not react to the
  message that called it.
- **A ship reacts to one kind of message at most once in a while.** The wait is longer on Easy and shorter on Hard. On Easy only one
  ship answers a mark, on the other levels two.
- **A reaction is a small push, not an interruption.** A ship reads messages at the moment its own tactics would choose anyway, and
  never breaks off an attack it has begun.
- **With no channel, a ship is exactly what it is alone.** Every family works the same without messages.

#### What each message does

Who sends each kind, how long it lives and who reacts is in the table under [Stats](#stats). In short:

- **Marks and attacks are read by the Fighters.** A Fighter answers a mark by taking one flank side of you, and answers the wind-up of
  a Bomber or a Missile Corvette. A Sniper answers a Swarm Drone's attack by settling where it stands.
- **Your boost is read by the ships that would punish it.** A Swarm Drone, a Fighter, a Bomber, a Mine Layer and a Missile Corvette each
  change their next move because you flew away fast: the Bomber drops mines, the Mine Layer plans a new line, the Missile Corvette fires
  an early salvo that does not seek.
- **Damage and retreat are read by the Support Ship.** It switches to the ship that was hit, or to the one that is retreating.
- **A break is read by the survivors and the Carrier** (see below).
- **A message that an ally was destroyed is sent for every death, and no ship reads it.**

> **Undecided:** whether some family should react to the destruction of an ally. Today the message goes nowhere.

- The Razor Drone sends a message but reads none. It reads only whether you have just stopped boosting, and waits for your rear.
- A Gatling Interceptor, the Twin Laser Drone, the Laser Tender, the bosses, the turrets and the Salvage Drone send nothing.
- The Carrier's tempo depends on a living Support Ship in its encounter: while one lives, its hangars launch faster and hold more.

#### When a group breaks

A formation breaks once, when the Support Ship of the encounter dies, or when half of the fighting ships that the encounter put there
are dead. Ships that came out of a Carrier's hangars do not count. The break posts a message and does three things:

- the survivors pull together on the middle of the ships that are left, for a short time, and then go back to what they were doing;
- a Carrier in the middle of its fight launches its next drones early;
- if the encounter has a reinforcement, the director calls it once (see [encounters](encounters.md)).

#### Waiting as a group

Ships of a group do not idle alone. In the hub, a ship that has noticed you wakes the others at once, and the group goes home
together once none of them is fighting (see [enemy behaviour](enemy_behaviour.md#open-space)). While they wait, a group moves in
patterns that suit it:

- Fighters and Gatlings fly behind their lead, in a loop.
- A Support Ship circles the ship it would ward, and from time to time a ship of a Carrier's escort docks with its Carrier, rests and flies out again.
- Drones that come out of a Carrier's hangars follow it, so a ship that is sent home goes to the Carrier.

The idle pattern of one family (ring, loop, figure of eight, short hops) is in its own `ENEMY.md`.

### States

A squad has no states of its own. The lead's attack window is open or closed, a ship's role is one of four, and an encounter is
intact or broken.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| [Enemy behaviour](enemy_behaviour.md) | A squad wakes together and returns together; one ship is enough to keep the others fighting. | [enemy behaviour](enemy_behaviour.md) |
| [Attack warnings](attack_warnings.md) | A lead's wind-up is what tells the flanks to start theirs. | [attack warnings](attack_warnings.md) |
| [Waves and level layouts](waves_and_layouts.md) | A formation only places ships; roles come from the squad. | [waves and level layouts](waves_and_layouts.md) |
| [Boss phases](boss_phases.md) | A Carrier launches early when the group breaks; its drones are a group of their own. | [boss phases](boss_phases.md) |
| Encounters | The channel belongs to one encounter; the director calls the reinforcement. | [encounters](encounters.md) |
| Difficulty | The wait before a ship reacts again, and how many ships answer one mark. | [difficulty.md](difficulty.md) |

## Stats

Values belong to the shared part, not to one ship. Each setting is named.

| Property | Value | Setting |
|---|---|---|
| Ships that attack at once in a squad of Swarm Drones or Fighters | 3: the lead and two flanks | each family's brain, from the roles of `SquadController` |
| Wait before a ship reacts to a kind again | 3.0 s on Normal | `SquadComms.REACT_COOLDOWN` |
| Speed above which you count as boosting | 1.15 × your cruise speed | `Encounter.BOOST_START_FACTOR` |
| Time below cruise before the boost has ended | 0.5 s | `Encounter.BOOST_END_HOLD` |
| Shortest gap between two "ally hit" messages for one ship | 0.5 s | `Encounter.DAMAGE_COALESCE` |
| Share of the fighting ships that must die to break a formation | one half | `Encounter.BREAK_LOSS_FRACTION` |
| How long the survivors pull together | 2.5 s | `Encounter.REGROUP_SECONDS` |

### The messages

| Message | Sent by | Lives | Who reacts |
|---|---|---|---|
| Target marked | the Sniper when it locks on; the Hacker Frigate when it starts its pulse warning | 3.0 s | a Fighter takes a flank side: one ship per side, two at most |
| Attack begins | the lead (or a lone ship) of the Swarm Drones and Fighters; the Bomber, Missile Corvette, Ram Corvette and Razor Drone as they wind up | 1.5 s | a Fighter, for a Bomber or a Missile Corvette; a Sniper, for a Swarm Drone |
| Player boosting | the encounter, while you fly above 1.15 × your cruise speed and the group is fighting | 1.5 s | Swarm Drone, Fighter, Bomber, Mine Layer, Missile Corvette |
| Ally hit | the encounter, for a ship that has lost hull, at most every 0.5 s | 1.0 s | the Support Ship |
| Retreat | the Heavy Gunship in an emergency; the Carrier in a panic | 3.0 s | the Support Ship |
| Reposition | the Sniper, Hacker Frigate or Mine Layer as they break off | 3.0 s | a Fighter keeps the mark alive |
| Formation broken | the encounter, once | 5.0 s | the survivors pull together; a Carrier launches early |
| Ally destroyed | the encounter, for each ship that dies | 3.0 s | nobody |

| Setting by difficulty | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| Wait before a ship reacts again (`EnemyDifficulty.COMMS`, `react_cooldown`) | 4.5 s | 3.0 s | 2.4 s | 2.4 s |
| Ships that answer one mark (`claim_slots`) | 1 | 2 | 2 | 2 |

## Implementation

### Owner scripts

`global/enemy_ai/squad_controller.gd` is the role board of one group: it holds roles and moves nothing. `global/enemy_ai/squad_comms.gd`
is the message channel of one encounter, `open_space/systems/encounters/encounter.gd` is what senses and posts the encounter's
messages, and `global/enemy_ai/idle_profile.gd` is the idle motion of a waiting ship. Code description:
[global_enemy_ai.md](../../architecture/modules/global_enemy_ai.md#squadcontroller),
[SquadComms](../../architecture/modules/global_enemy_ai.md#squadcomms),
[IdleProfile](../../architecture/modules/global_enemy_ai.md#idleprofile).

### Who uses it

The Swarm Drone, the Fighter and the Gatling Interceptor read their roles from the board. Every family that reads or sends messages has a *Squad reactions* part in its `ENEMY.md`; the families are named in the table of messages.

### Tests

`tests/unit/test_squad_controller.gd` (roles, sides, the window), `tests/unit/test_squad_comms.gd` (life, delivery, claims),
`tests/integration/test_squad_comms_routing.gd`, `tests/integration/test_squad_comms_sensing.gd` (what the encounter senses and posts),
`tests/unit/test_idle_profile.gd`, `tests/integration/test_idle_profile_families.gd` and `test_idle_escort.gd` (idle motion), `tests/integration/test_fighter_squad.gd` and `test_wave_squads.gd` (squads of fighters and of a wave). Each family's own squad behaviour is gated in its
`test_<family>*.gd` files.
