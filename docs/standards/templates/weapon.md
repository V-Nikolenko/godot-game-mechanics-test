# Weapon template

Use it for a main weapon or a sub-weapon: `docs/game/weapons/<id>.md`. Rules: [documentation.md](../documentation.md).
No weapon page exists yet: take facts from the code in `assault/scenes/player/weapons/`, and see
[Player ship](../../architecture/modules/assault.md#player-ship) for how the two kinds are fired.

````markdown
# <Name> — <main weapon | sub-weapon>

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <When the player wants it, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

## Design

### Firing pattern

<What happens on press, hold and release; what leaves the ship and where it goes.>

### Heat and cooldown

<What firing costs and what stops the player firing.>

### What stops the shot

<Hits, armour, shields, cover, range.>

### Strengths and weaknesses

<What it is good and bad against.>

### How it is unlocked

<Where the player gets it, or that a new profile has it.>

## Stats

| Property | Value | Setting |
|---|---|---|
| Damage | <value> | `<damage>` |
| <property> | <value> | `<exported name or resource field>` |

## Implementation

### Weapon resource

<The `.tres` file of the mode or sub-weapon, its id and its class.>

### Behaviour script

<The behaviour or launcher that fires it, and the state that drives it.>

### Projectile

<Projectile scene and script, who frees it, what it collides with.>

### HUD icon

<The menu and HUD icon fields and who reads them.>

### Tests

<Test files and what each covers.>

## Proposals

<Ideas that are not built. Delete the section when there are none.>
````
