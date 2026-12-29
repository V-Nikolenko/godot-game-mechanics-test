# Enemy weapon family template

Use it for a family of enemy weapons that several ships use: one page in the family's folder under
`assault/scenes/projectiles/`, named after the family (`ROUNDS.md`, `ROCKETS.md`, `BEAMS.md`, `MINES.md`). Rules:
[documentation.md](../documentation.md). Good examples: [ROUNDS.md](../../../assault/scenes/projectiles/enemy_bullet/ROUNDS.md),
[ROCKETS.md](../../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md).

An enemy weapon that has exactly one firer is a section of the firer's document, not a family page. A value that a
launcher overrides is in the launcher's document; the family page marks it "set by <launcher>" and links it.

````markdown
# <Family> — <what they are>

**Status:** Implemented

<What the family is, in one sentence.> <What the player has to do about it, in one sentence.>

**Concepts:** [projectiles](<relative path>/docs/game/systems/projectiles.md) · [<other shared page>](<relative path>)

## Design

### Rules of play

<What every kind of the family shares. Rules that belong to a system page are links, not retellings.>

### <Kind>

<One section per kind: what it looks like, what it does to its target, what ends it. No numbers.>

### Who fires them

| Launcher | Kinds | Link |
|---|---|---|
| <ship or mount> | <kinds> | [<launcher>](<path to its document>) |

## Stats

| Kind | <Property> | <Property> | Setting |
|---|---|---|---|
| <kind> | <value or "set by <launcher>"> | <value> | `<export or resource field>` |

<One table per kind when the kinds have different properties.>

## Implementation

### Owner scripts

<The scripts and scenes of the family, the class each declares, what each owns.>

### The contract with a launcher

<How a launcher picks a kind, how it sizes the pool, which values it may override, who frees the projectile.>

### Traps

<Things that fail without a message, with the test that guards each.>

### Tests

<Test files and what each covers.>

### Files

```text
<directory>/
└── <file>    <what it holds>
```
````
