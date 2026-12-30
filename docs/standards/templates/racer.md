# Racer template

Use it for a racer of the race mode: `RACER.md` in the racer's scene folder under `assault/scenes/race/racers/`. Rules:
[documentation.md](../documentation.md). Good example: [Pacer](../../../assault/scenes/race/racers/pacer/RACER.md). The rules
every racer follows (top speed, pads, brake, lethal contact, shield charges) are on the
[race page](../../game/systems/race.md): the racer page states only its own states and values and links the rest.

````markdown
# <Name> — <role>

**Status:** Implemented — the race cannot be opened from the hub

<What it is, in one sentence.> <What the player has to do about it, in one sentence.>

**Concepts:** [race](<relative path>/docs/game/systems/race.md)

## Design

### Behaviour

<Each state in words: when it enters, what it does, when it leaves. Say what the racer does when nothing else applies.>

### Attacks

<The weapon, how it picks its target, its range.>

### Telegraphs

<What the player sees before the racer does something that hurts or blocks.>

### Counterplay

<How the player passes it, outruns it or beats it.>

> **Undecided:** <an open question; delete this line when there is none>

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | <value> | `<field>` |
| Top speed | <value> | `<field>` |
| Speed decay | <value> | `<field>` |
| Shield charges | <value> | `<field>` |

> **Undecided:** <the open question about the shield charges, while its row under *Undecided* in discrepancies.md is open>

<One table per state, or one table with a *State* column. The setting is written `<state script>` → `<export>`.>

| State | Property | Value | Setting |
|---|---|---|---|
| <state> | <property> | <value> | `<state script>` → `<export>` |

## Implementation

### Scene

<Root script, child nodes, the weapon node, resources.>

### States

<The state graph as a text diagram, with the transitions and what triggers each. The dodge reflex every racer shares is a
link, not a retelling.>

```text
<state> ──<trigger>──▶ <state>
```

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
