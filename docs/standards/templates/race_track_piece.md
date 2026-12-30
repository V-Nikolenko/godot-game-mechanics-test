# Race track piece template

Use it for the one shared page of the race track, [RACE_HAZARDS.md](../../../assault/scenes/race/track/RACE_HAZARDS.md):
one `##` block per piece. A new piece adds a block there, not a file. Rules: [documentation.md](../documentation.md). The
index rows of the pieces link the piece's `##` heading, so the heading is the piece's name and does not change. The rules
of the race (what a lethal piece does to a ship, what a pad gives) are on the [race page](../../game/systems/race.md).

````markdown
# Race track pieces — <what they are for>

**Status:** Implemented — the race cannot be opened from the hub

<What the pieces are, in one sentence.> <What the player has to do about them, in one sentence.>

**Concepts:** [race](<relative path>/docs/game/systems/race.md)

**On this page:** [The hazard contract](#the-hazard-contract) · [<Piece>](#<piece-heading>) · [Tests](#tests) · [Files](#files)

## The hazard contract

<The shared rule of lethal pieces in one sentence, and a link to the race page. Then the code contract for an author of a
new piece: the group, the methods a piece implements, who polls it.>

## <Piece name>

**Status:** <label — note> <Only when this piece's note differs from the page's, for example a piece placed nowhere.>

<What it is, in one sentence.> <What the player has to do about it, in one sentence.>

### Design

<Its role, who it affects, the contact rule, what the player sees before it hurts, how it ends, how it breaks.>

### Stats

| Property | Value | Setting |
|---|---|---|
| <property> | <value> | `<exported name or resource field>` |

### Implementation

<The script, the scene, the group it joins, where it is placed.>

## Tests

<Test files and what each covers.>

## Files

```text
<directory>/
└── <file>    <what it holds>
```
````
