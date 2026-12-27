# Boss template

Use it for a boss, or a large ship with destructible parts and a phase ladder: `ENEMY.md` in the scene folder. Good
examples: [Space Fortress](../../../assault/scenes/enemies/space_fortress/ENEMY.md),
[Dreadnought](../../../assault/scenes/enemies/dreadnought/ENEMY.md),
[Carrier](../../../assault/scenes/enemies/carrier/ENEMY.md).

**Start from the [enemy template](enemy.md)** and keep all of it. Add only the parts below, each under its section.

````markdown
## Design

### Parts

<Each part in words, what it does for the boss, and what the player gains by destroying it.>

### Phase ladder

<Each phase: what starts it, what changes, what the player sees. Say which parts can be destroyed in which order.>

### Escorts

<What launches, from where, and what stops the launches.>

### Death

<What kills it, what happens on screen, what it leaves behind.>

## Stats

### Parts

| Part | Role | Health | Starts | Setting |
|---|---|---|---|---|
| <part> | <weapon, engine, core, …> | <value> | <open or locked> | `<config field>` |

## Implementation

### Part nodes

<Part nodes and their ids, how the hull treats hits, shields on parts.>

### Phase driver

<Driver nodes and phase ids, triggers, what each entry forwards to, the phase snapshot and its test.>

### Reinforcement bays

<Bays, triggers, caps, the escort container.>

### Placement

<Which level sections and hub positions hold it, and the rules that keep it there.>

## Proposals

<Ideas that are not built. Delete the section when there are none.>
````
