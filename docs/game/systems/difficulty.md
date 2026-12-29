# Difficulty — what the setting changes and what it never changes

**Status:** Implemented — every number on this page is a judgement; none was play-tested.

Difficulty makes enemies act sooner or later, aim better or worse and coordinate more or less. It never makes them tougher or
their hits harder: a ship has the same health, damage, speed and size at every level. You pick the level in Settings.

**Concepts:** [enemy behaviour](enemy_behaviour.md) (how long a ship notices and fights) · [attack warnings](attack_warnings.md)
(the warning time that Easy lengthens and Hard shortens) · [squads and messages](squads.md) (the waits that coordination scales) ·
[waves and level layouts](waves_and_layouts.md) (what a mission spawns) · [enemy routes](enemy_routes.md) (ships on a path
always play as on Normal) · [encounters](encounters.md) (the hub's budget and timing per level)

**On this page:** [The four levels](#the-four-levels) · [What it changes](#what-it-changes) · [What it never changes](#what-it-never-changes) ·
[Tactics that switch on by level](#tactics-that-switch-on-by-level) · [Where the level takes effect](#where-the-level-takes-effect) ·
[Enemies with no difficulty](#enemies-with-no-difficulty) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

#### The four levels

The levels are Easy, Normal, Hard and Very Hard. Normal is the default and the level every value in the other documents is
written for. The choice is saved with the other settings and survives closing the game.

You change it in the pause menu, under Settings, in every place that has a pause menu: the hub, a mission and Infiltration. The
race has none. The Settings screen does not tell you that, inside a mission, a change waits for the next start (see
[Where the level takes effect](#where-the-level-takes-effect)).

#### What it changes

Difficulty changes how enemies act, not what they are:

- **Warnings.** An attack's warning lasts longer on Easy and shorter on Hard and Very Hard, but never shorter than a
  floor (see [Stats](#stats)). A warning that is already shorter than the floor at Normal is not raised to it.
- **Pauses between attacks.** Easy waits longer between attacks, Hard and Very Hard shorter.
- **Decisions.** A ship notices, re-plans and repositions more slowly on Easy and faster above it.
- **Aim.** On Easy a ship aims worse and leads you less, and its shots scatter wider. On Hard and Very Hard it aims better,
  leads you more and scatters less.
- **Teamwork.** The waits that let squad members take turns are longer on Easy and shorter above it.
- **Rockets.** Enemy rockets turn more slowly on Easy and faster above it, up to a cap.
- **Some tactics** exist only at some levels ([below](#tactics-that-switch-on-by-level)).
- **What a mission contains.** A mission's layout can add or leave out ships and attacks per level. A spawn, a cue or an event is in all four levels unless its author narrowed it (the default is all four); stretches, waves and stops are never narrowed.
- **The hub's random encounters.** The budget for random encounters and the time between them scale with the level: see
  [encounters](encounters.md).

A harder level shortens a pause only down to a safe limit: a weapon that is still busy when its pause ends would otherwise
fire less often, not more. Such a pause stays longer than the weapon's busy time.

#### What it never changes

Health, shields and armour, damage dealt and taken, ship speed, size and reach, the points an enemy pays, the star thresholds,
asteroids, hazards, pickups and the race. The player's ship is not touched either. Only enemy behaviour and, in a mission,
which ships a layout spawns move with the level.

#### Tactics that switch on by level

Besides the scaled numbers, some enemies use a tactic only from a certain level, or use it more eagerly. These are in the enemy's
own document, not here; the idea is that difficulty decides **whether** and **how eagerly** a tactic is used, never its distances,
and the random draws are the same at every level. The families concerned:

- **Bosses and the Carrier** commit fewer attacks at once on Easy and more above it: [Carrier](../../../assault/scenes/enemies/carrier/ENEMY.md),
  [Space Fortress](../../../assault/scenes/enemies/space_fortress/ENEMY.md), [Dreadnought](../../../assault/scenes/enemies/dreadnought/ENEMY.md).
  The Carrier also holds its drone screen longer at higher levels and, on Very Hard, answers a player who crosses over with its other side beam.
- **Space Fortress and Dreadnought.** On Easy the Fortress only keeps out of the dangers around it and the Dreadnought never herds you;
  above Easy both try to push you toward a danger, the Fortress harder at higher levels.
- **Heavy Gunship** takes cover behind a wreck when it boosts from Normal up, and when it vents on Very Hard only:
  [Heavy Gunship](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md).
- **Rockets** go round cover from Normal up, never on Easy, and a launcher whose line is blocked swaps to a guided rocket from Normal up:
  [Missile Corvette](../../../assault/scenes/enemies/missile_corvette/ENEMY.md).
- **Jamming Tower** speeds up its linked turrets more at higher levels: [Jamming Structure](../../../assault/scenes/enemies/jamming_structure/ENEMY.md).
- **Hacker Frigate**'s pulse also locks your abilities, on Very Hard only: [Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md).
- **Razor Drone** fakes and reverses more often at higher levels: [Razor Drone](../../../assault/scenes/enemies/razor_drone/ENEMY.md).
- **Sniper** draws a decoy line on Very Hard, and from Hard on picks its firing spot among more candidates, turns further between
  spots and jitters its aim more: [Sniper](../../../assault/scenes/enemies/sniper/ENEMY.md).

#### Where the level takes effect

- **An enemy keeps its level.** It takes the level it appears with and never changes it, whatever you do in Settings later.
- **In the hub** a change reaches the next enemies that appear, the next random encounter and the time to the one after.
  Groups already out keep theirs. The time of the first random encounter is fixed when the hub loads.
- **In a mission** the level is read once, when the mission loads. A restart, also after GAME OVER, reads it again.
- **Ships on a path play as on Normal at every level.** The level changes a mission through what its layout spawns and cues:
  extra ships, and extra or missing attacks, per level.
- **Ships that fly no path do take the level.** In a mission that is the Space Fortress, the turret pair, the jamming tower and its
  linked turrets. The Fortress's escorts fly paths, so they play as on Normal.

> **Undecided:** the Settings screen does not tell you that a change waits for the next start while a mission runs. Whether it
> should is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### Enemies with no difficulty

The Bonus Drone, the Salvage Drone, the Laser Emitter, the Power Source and the Shield Generator have nothing a level could tune: they
never attack, or have nothing but hit points. They play the same at every level.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Attack warnings | Warning time scales with the level and keeps a floor | [attack_warnings.md](attack_warnings.md) |
| Enemy behaviour | Notice and decision times scale | [enemy_behaviour.md](enemy_behaviour.md) |
| Squads | The waits between squad turns scale | [squads.md](squads.md) |
| Waves and layouts | A layout can include or leave out a spawn or a cue per level | [waves_and_layouts.md](waves_and_layouts.md) |
| Enemy routes | A ship on a route is always Normal | [enemy_routes.md](enemy_routes.md) |
| Hub encounters | Budget and interval scale | [encounters](encounters.md) |
| Scoring | Points and star thresholds are the same at every level | [scoring.md](scoring.md) |

### What is saved

The chosen level, with the other settings.

## Stats

Normal is 1.0 in every row. A row multiplies the value an enemy ships with, except aim.

| Category | Easy | Normal | Hard | Very Hard | What it scales |
|---|---|---|---|---|---|
| `decision` | ×1.4 | 1.0 | ×0.8 | ×0.7 | notice, re-plan and reposition times |
| `telegraph` | ×1.3 | 1.0 | ×0.85 | ×0.8 | warnings |
| `cooldown` | ×1.3 | 1.0 | ×0.8 | ×0.75 | time between attacks |
| `coordination` | ×1.5 | 1.0 | ×0.8 | ×0.8 | squad waits |
| `lead` | ×0.6 | 1.0 | ×1.2 | ×1.2 | aiming ahead of the player |
| `spread` | ×1.3 | 1.0 | ×0.8 | ×0.8 | scatter |
| `guidance` | ×0.75 | 1.0 | ×1.15 | ×1.2 | rocket turning (capped at 1.76 rad/s) |
| `accuracy` | ×0.5 | unchanged | +0.15 | +0.15 | aim quality, kept between 0 and 1 |

The `accuracy` row is a formula, not a factor: on Easy the aim value is multiplied by `ACCURACY_EASY_FACTOR` (0.5); on Hard and Very
Hard `ACCURACY_HARD_BONUS` (0.15) is added; the result is kept between 0 and 1. The other rows are `EnemyDifficulty.FACTORS`.

| Floor | Value | Setting |
|---|---|---|
| Warning (`telegraph`) | 0.25 s | `GLOBAL_FLOORS` |
| Decision (`decision`) | 0.1 s | `GLOBAL_FLOORS` |

A floor never rises above the value an enemy ships with: a Normal value already below it stays. A field may have its own floor
or ceiling as well; the larger floor wins. An integer never rounds down to 0 from 1 or more. The hub's per-level numbers are on
[encounters](encounters.md). Single values per enemy are in each enemy's document.

> Every number above is a judgement and none was play-tested. Easy's and Hard's feel is not confirmed.

## Implementation

### Owner scripts

`global/enemy_ai/enemy_difficulty.gd` (`EnemyDifficulty`) holds the level, the table `FACTORS`, `GLOBAL_FLOORS`, the accuracy formula
(`ACCURACY_EASY_FACTOR`, `ACCURACY_HARD_BONUS`) and the applier. `BaseEnemy` resolves and applies the level once at its first
`_enter_tree()`. The saved level is in `SettingsState`; the Settings row is in `global/ui/pause_menu/settings_panel.gd`. A mission
director stamps its level on what it spawns; the hub's `EncounterDirector` reads the live level.

The seam, the maps each config declares, the applier and the roster gate are described in
[Enemy difficulty](../../architecture/modules/global_enemy_ai.md#enemy-difficulty); layout masks and seeds in
[Difficulty variants](../../architecture/modules/assault_levels.md#difficulty-variants).

### Tests

`tests/integration/test_difficulty_seam.gd` (the applier), `test_difficulty_identity.gd` (nothing forbidden changes at any level),
`test_difficulty_roster.gd` (what a new enemy owes), `test_difficulty_layouts.gd` (masks and seeds), `test_difficulty_director.gd`
(hub). The rules for writing a test at another level are in [Difficulty in tests](../../../tests/README.md#difficulty-in-tests).
