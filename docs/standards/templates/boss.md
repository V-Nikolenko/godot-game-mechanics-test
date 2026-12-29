# Boss template

Use it for the two bosses (Space Fortress, Dreadnought) and for the large ships built the same way, the Carrier and the
Heavy Gunship: `ENEMY.md` in the scene folder. Rules: [documentation.md](../documentation.md). Good examples:
[Space Fortress](../../../assault/scenes/enemies/space_fortress/ENEMY.md),
[Dreadnought](../../../assault/scenes/enemies/dreadnought/ENEMY.md),
[Carrier](../../../assault/scenes/enemies/carrier/ENEMY.md),
[Heavy Gunship](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md).

It is the [enemy template](enemy.md) with the boss parts placed inside its sections, in the same order. The enemy docs
gate checks the checklist (`## Design checklist`, the `**Combat verb:**` line, rows 1 to 17, `**Known gaps:**`) on a
boss page like on every `ENEMY.md`.

````markdown
# <Name> — <role>

**Status:** <Implemented | Experimental | Designed, not implemented | Proposed> — <note, optional>

<What it is, in one sentence.> <What the player has to do about it, in one sentence.>

**Concepts:** [<shared page>](<relative path>)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

<Keep the line when the page is longer than 100 lines. List the main headings.>

## Design

### Behaviour

<Trigger, then what it does, then how it ends. How it moves, what distance it keeps, how it attacks.>

### Parts

<Each part in words, what it does for the boss, and what the player gains by destroying it. The rule of how parts take
damage is a link to [destructible parts](../../../../docs/game/systems/destructible_parts.md), not a retelling.>

### Phase ladder

<Each phase: what starts it, what changes, what the player sees. Say which parts can be destroyed in which order. The
rule is a link to [boss phases](../../../../docs/game/systems/boss_phases.md).>

### Escorts

<What launches, from where, and what stops the launches. How escorts act as a group is a link to
[squads](../../../../docs/game/systems/squads.md).>

### Death

<What kills it, what happens on screen, what it leaves behind. Wrecks: a link to
[wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md).>

### Telegraphs

<What the player sees before each attack hurts.>

### Counterplay

<How the player beats it or gets away.>

### Assault and Open Space

<Only what differs between the two modes.>

### Difficulty

<What changes with the difficulty, without numbers: one sentence and a link to
[difficulty](../../../../docs/game/systems/difficulty.md). This element's own values go in the second Stats table.>

> **Undecided:** <an open question; delete this line when there is none>

## Design checklist

**Combat verb:** <the one question it asks the player>?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | <answer and its evidence> |
| 2 | Preferred combat distance? | <answer and its evidence> |
| 3 | Movement signature? | <answer and its evidence> |
| 4 | How does it attack? | <answer and its evidence> |
| 5 | Player approaches from behind? | <answer and its evidence> |
| 6 | Player boosts away? | <answer and its evidence> |
| 7 | Fights off-screen? | <answer and its evidence> |
| 8 | Retreat or reposition? | <answer and its evidence> |
| 9 | Distinct telegraph? | <answer and its evidence> |
| 10 | Does killing it change the encounter? | <answer and its evidence> |
| 11 | Works in Open Space without camera coordinates? | <answer and its evidence> |
| 12 | Same behaviour in Assault, constrained and on a route? | <answer and its evidence> |
| 13 | Does its sprite communicate its state? | <answer and its evidence> |
| 14 | Armour, shields, weak points? | <answer and its evidence> |
| 15 | Works alone? | <answer and its evidence> |
| 16 | Better combined with? | <answer and its evidence> |
| 17 | Deterministic tests? | <the test files> |

**Known gaps:** <what is missing or not play-tested, and whether it is accepted>.

## Variants

`<variant_directory>` (<path of its scene folder>) <what differs>. Its question is "<question>?"

<Delete the whole section when there is no variant without its own file.>

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | <value> | `<max_health>` |
| <property> | <value> | `<exported name or resource field>` |

No points here: they are on [scoring](../../../../docs/game/systems/scoring.md).

### Parts

| Part | Role | Health | Starts | Setting |
|---|---|---|---|---|
| <part> | <weapon, engine, core, …> | <value> | <open or locked> | `<config field>` |

### Phase thresholds and timings

| Property | Value | Setting |
|---|---|---|
| <threshold or timing> | <value> | `<field>` |

### Difficulty

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| <property> | <value> | <value> | <value> | <value> | `<field>` |

The rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Implementation

### Scene

<Root script, child nodes, config resource, pools.>

### Brain and phases

<Brain class, its phases, what moves it from one to the next. Signals it emits.>

### Part nodes

<Part nodes and their ids, how the hull treats hits, shields on parts.>

### Phase driver

<Driver nodes and phase ids, triggers, what each entry forwards to, the phase snapshot and its test.>

### Reinforcement bays

<Bays, triggers, caps, the escort container.>

### Weapons

<Attack nodes or mounts, rounds, pools, who ticks them.>

### Route actions

<This ship's own actions and their values, and the file that accepts them. The shared rule is a link to
[enemy routes](../../../../docs/game/systems/enemy_routes.md).>

### Encounter use

<The messages this ship posts and answers. The shared rule is a link to
[encounters](../../../../docs/game/systems/encounters.md) and [squads](../../../../docs/game/systems/squads.md).>

### Placement

<Which level sections and hub positions hold it, and the rules that keep it there. The builder call that spawns it.>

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
