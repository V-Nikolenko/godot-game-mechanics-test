# Pickup template

Use it for a pickup: `docs/game/pickups/<id>.md`. Rules: [documentation.md](../documentation.md). No pickup page
exists yet; the current text is the table under
[Pickups](../../architecture/modules/global.md#pickups-globalpickups).

````markdown
# <Name> — pickup

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <What the player gets by taking it, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

## Design

### Effect

<What changes for the player, and how long it lasts.>

### One-time or respawning

<Whether it comes back when the level or the game is loaded again.>

### Where it is found

<Places in the game, or that nothing places it.>

### Message

<What the player reads on taking it, or that there is none.>

## Stats

| Property | Value | Setting |
|---|---|---|
| <property> | <value> | `<exported name or resource field>` |

## Implementation

### Script

<Pickup class, its scene, inspector choices.>

### Save store

<Which store remembers it, and what the persistent id does.>

### Physics layer

<Layer and mask, by name, and which bodies can take it.>

### Placement

<Scenes that hold one, and tests that require a placement.>

## Proposals

<Ideas that are not built. Delete the section when there are none.>
````
