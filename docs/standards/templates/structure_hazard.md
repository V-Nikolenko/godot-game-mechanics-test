# Structure and hazard template

A hazard uses `HAZARD.md`, a structure uses `STRUCTURE.md`, both in the scene folder. Rules:
[documentation.md](../documentation.md). Good examples:
[gravity well](../../../assault/scenes/hazards/gravity_well/HAZARD.md),
[wreck](../../../assault/scenes/hazards/wreck/HAZARD.md),
[laser fence](../../../assault/scenes/structures/laser_fence/STRUCTURE.md).

````markdown
# <Name> — <role>

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <What the player has to do about it, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

## Design

### Movement

<How it moves and what sets its path. Leave out for something that stands still.>

### Who it affects

<The player, enemies, both; which ships are spared.>

### Field or contact rule

<What happens inside its area or on touch.>

### Telegraph

<What the player sees before it hurts.>

### How it ends

<How long it lasts, what removes it.>

### How it is destroyed

<What damages it and what destroying it changes.>

## Stats

| Property | Value | Setting |
|---|---|---|
| <property> | <value> | `<exported name or resource field>` |

## Implementation

### Nodes

<Root script, child nodes, scene files.>

### How it works

<The code behind the rules above: movement, damage, what happens on death.>

### Lifetime

<Who spawns it and who frees it.>

### How AI avoids it

<What it registers for enemies to steer round, or that it registers nothing.>

### Placement

<Where it is placed, and rules about which level sections may hold it.>

### Files

```text
<directory>/
└── <file>    <what it holds>
```

### Tests

<Test files and what each covers.>

## Proposals

<Ideas that are not built. Delete the section when there are none.>
````
