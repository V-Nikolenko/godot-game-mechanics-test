# Upgrade template

Use it for a ship module or a permanent upgrade: `docs/game/upgrades/<id>.md`. Rules:
[documentation.md](../documentation.md). Good example: the module entries of
[SHIP_MODULES.md](../../../global/ship_modules/SHIP_MODULES.md).

````markdown
# <Name> — <ship module | permanent upgrade>

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <Why the player would take it, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

## Design

### Slot and kind

<The ship slot, or none for a permanent upgrade. Passive, active, or both.>

### Effect

<What changes for the player, and how an active effect starts and ends.>

### Cost or cooldown

<What using it costs and when it is ready again.>

### Assault and Open Space

<Only what differs between the two modes.>

### How it is unlocked

<Where the player gets it.>

## Stats

| Property | Value | Setting |
|---|---|---|
| <property> | <value> | `<exported name or field>` |

## Implementation

### Module script

<Class, the methods it overrides, the player fields it writes.>

### Id and slot

<The id, the slot, where both are listed.>

### Save store

<Which store keeps the unlock and the equipped state.>

### Tests

<Test files and what each covers.>

## Proposals

<Ideas that are not built. Delete the section when there are none.>
````
