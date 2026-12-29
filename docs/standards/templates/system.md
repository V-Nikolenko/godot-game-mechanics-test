# System template

Use it for a gameplay system: `docs/game/systems/<id>.md`. Rules: [documentation.md](../documentation.md). Good
example of rules of play kept apart from internals: [scoring](../../game/systems/scoring.md) and the
[*Scoring* section of the Assault code description](../../architecture/modules/assault.md#scoring).

Every page gets one row under *Gameplay systems* of the [game reference](../../game-reference.md), linked without a
heading. Keep the `**On this page:**` line only when the page is longer than 100 lines.

````markdown
# <Name> — <role>

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <What it asks of the player, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

**On this page:** [<heading>](#<anchor>) · [<heading>](#<anchor>)

## Design

### Rules of play

<The rules as the player meets them.>

### States

<The states the system can be in, and what moves it between them.>

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| <element or system> | <one sentence> | [<page>](<relative path>) |

### What is saved

<What survives leaving the level or closing the game.>

## Stats

| Property | Value | Setting |
|---|---|---|
| <property> | <value> | `<exported name or resource field>` |

## Implementation

### Owner scripts

<The scripts and autoloads that run the system.>

### Signals

<Who emits what, and who listens.>

### Data

<Resources and save files.>

### Who uses it

<Modes, scenes and elements that depend on it.>

### Tests

<Test files and what each covers.>

## Proposals

<Ideas that are not built. Delete the section when there are none.>
````
