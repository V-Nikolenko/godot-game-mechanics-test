# Enemy template

Use it for an enemy, a stationary enemy or an enemy variant: `ENEMY.md` in the scene folder. Rules:
[documentation.md](../documentation.md). Good examples: [fighter](../../../assault/scenes/enemies/fighter/ENEMY.md),
[defense turret](../../../assault/scenes/enemies/defense_turret/ENEMY.md). The enemy docs gate checks the checklist.

````markdown
# <Name> — <role>

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <What the player has to do about it, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

## Design

### Behaviour

<Trigger, then what it does, then how it ends. How it moves, what distance it keeps, how it attacks.>

### Telegraphs

<What the player sees before each attack hurts.>

### Counterplay

<How the player beats it or gets away.>

### Assault and Open Space

<Only what differs between the two modes.>

### Difficulty

<What changes with the difficulty, without numbers: this element's own changes in one sentence, and a link to
[difficulty](../../../../docs/game/systems/difficulty.md) for the shared rule.>

> **Undecided:** <an open question; delete this line when there is none>

## Design checklist

**Combat verb:** <the one question it asks the player>?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | <answer and its evidence> |
| 2 | Preferred combat distance? | <answer and its evidence> |
| 3 | Movement signature? | <answer and its evidence> |
| 4 | How does it attack? | <answer and its evidence> |
| 5 | Player approaches from behind? | <answer and its evidence> |
| 6 | Player boosts away? | <answer and its evidence> |
| 7 | Fights off-screen? | <answer and its evidence> |
| 8 | Retreat or reposition? | <answer and its evidence> |
| 9 | Distinct telegraph? | <answer and its evidence> |
| 10 | Does killing it change the encounter? | <answer and its evidence> |
| 11 | Works in Open Space without camera coordinates? | <answer and its evidence> |
| 12 | Same behaviour in Assault, constrained and on a route? | <answer and its evidence> |
| 13 | Does its sprite communicate its state? | <answer and its evidence> |
| 14 | Armour, shields, weak points? | <answer and its evidence> |
| 15 | Works alone? | <answer and its evidence> |
| 16 | Better combined with? | <answer and its evidence> |
| 17 | Deterministic tests? | <the test files> |

**Known gaps:** <what is missing or not play-tested, and whether it is accepted>.

## Variants

`<variant_directory>` (<path of its scene folder>) <what differs>. Its question is "<question>?"

<Delete the whole section when there is no variant without its own file.>

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | <value> | `<max_health>` |
| <property> | <value> | `<exported name or resource field>` |

<No points: they are on [scoring](../../../../docs/game/systems/scoring.md).>

<Difficulty values go in a second table with one column per level, naming the setting.>

## Implementation

### Scene

<Root script, child nodes, config resource, pools.>

### Brain and phases

<Brain class, its phases, what moves it from one to the next. Signals it emits.>

### Weapons

<Attack nodes or mounts, rounds, pools, who ticks them.>

### Route actions

<What it can do on an Assault route with its brain suspended: this ship's own actions and their values, and the file that
accepts them. The shared rule is a link to [enemy routes](../../../../docs/game/systems/enemy_routes.md).>

### Encounter use

<How Open Space encounters spawn and lead it: the messages this ship posts and answers, its idle profile. The shared rule
is a link to [encounters](../../../../docs/game/systems/encounters.md) and [squads](../../../../docs/game/systems/squads.md).>

### Spawning

<The builder call, where it is placed, rules about which level sections may hold it.>

### Tests

<Test files and what each covers.>

### Files

```text
<directory>/
└── <file>    <what it holds>
```

## Proposals

<Ideas that are not built. Delete the section when there are none.>
````
