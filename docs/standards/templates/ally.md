# Ally template

Use it for an ally ship that fights on the player's side: `ALLY.md` in the ally's scene folder. Rules:
[documentation.md](../documentation.md). Who can hit an ally and what an ally can hit is told once, on the
[projectiles page](../../game/systems/projectiles.md): the ally page links it.

````markdown
# <Name> — <role>

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <What the player can expect from it, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

## Design

### Behaviour

<When it appears, how it moves, what it does with the player's position.>

### Weapon

<What it fires, at what, how often.>

### Who it can hit and what hits it

<One sentence in words and a link to [projectiles](<relative path>/docs/game/systems/projectiles.md).>

### How it ends

<What removes it: its health, the end of the level, a route end.>

> **Undecided:** <an open question; delete this line when there is none>

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | <value> | `<field>` |
| <property> | <value> | `<exported name or resource field>` |

## Implementation

### Scene

<Root script, child nodes, config resource.>

### Route use

<What it does on an Assault route, the actions that name it.>

### Weapon

<The attack node or mount, the round and its pool, who ticks it.>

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
