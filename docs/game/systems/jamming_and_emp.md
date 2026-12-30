# Jamming and EMP — switching off abilities, boosts and ships

**Status:** Implemented

Jamming and EMP attack your tools and not your hull. A jamming field refuses your special abilities and rockets while you
stand in it, a pulse mine weakens your boosts, and an EMP does both at once, and also stops enemy ships dead. A hacking
frigate goes one step further: it turns your own homing rockets against you.

**Concepts:** [hazards](hazards.md) (a jamming field and an EMP zone are hazards) · [projectiles](projectiles.md) (what
a guided rocket is, and what a bullet does in a field) · [health and armour](health_and_armour.md) ·
[attack warnings](attack_warnings.md) · [Jamming Structure](../../../assault/scenes/enemies/jamming_structure/ENEMY.md) ·
[Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md) ·
[EMP Zone](../../../assault/scenes/hazards/emp_zone/HAZARD.md) · [mines](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md) ·
[EMP Blast](../../../global/ship_modules/SHIP_MODULES.md#46-empblastmodule--electromagnetic-pulse) · [difficulty](difficulty.md)

**On this page:** [Three ways to lose your tools](#three-ways-to-lose-your-tools) · [Jammers](#jammers) ·
[Guided rockets in a jamming field](#guided-rockets-in-a-jamming-field) · [The turret link](#the-turret-link) ·
[EMP on enemies](#emp-on-enemies) · [Where an EMP comes from](#where-an-emp-comes-from) ·
[Hijacked rockets](#hijacked-rockets) · [States](#states) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

#### Three ways to lose your tools

Three effects can land on your ship. None of them touches your hull, your thrust, your turning or your main gun. They
differ in what they stop, where they come from and how long they last.

| | Ability lock | Boost disruption | EMP |
|---|---|---|---|
| **Stops** | The abilities on **H** and the sub-weapon rockets on **K**. A refused press is consumed and spends nothing. | Every boost: the Shift boost, the Boost Drive, the dash and the warp. They get weaker, and below a floor they are refused. | Both of the others. Boosts are cut to nothing. |
| **Never touches** | Main weapon, movement, boost, dash, warp, weapon switch, passive modules, and the cooldowns, which go on counting. | Cruise speed, thrust, turning, firing, the ability lock. | The same: hull, movement and the main weapon. |
| **Comes from** | A lit jamming field, an EMP, a Hacker Disruptor, and a Hacker Frigate on Very Hard. | A pulse mine. | An EMP mine, an EMP zone. |
| **Lasts** | While you are inside a field, and then a short stabilising delay after you leave. A timed lock ends at once, with no delay. | The time it is given. The strongest strength and the longest time win; two never add up. | The time it is given. The longest wins. |
| **You see** | Amber static on the ship, a JAMMED chip beside the weapon icon with a bar of the delay, and a padlock on the sub-weapon icon. A refused press flashes them. | A violet spark ring round the ship, and in Open Space a violet, flickering boost bar. | Both of the others. |

- **A press that is refused costs nothing.** No energy is spent, no cooldown starts, and the press does not reach the
  module. Pressing the sub-weapon while it is still cooling down is not a refusal, because nothing would have fired anyway.
- **The Boost Drive follows its key.** In Assault it sits on **H**, so a lock stops it and a disruption weakens it. In
  Open Space it sits on **Shift**, so a lock leaves it alone and only a disruption or an EMP stops it.
- **A disrupted boost only loses its excess.** Cruise speed is never reduced. Only the part of a boost above it shrinks,
  and a warp blink or a dash shortens by the same share. Below the floor the boost, dash or warp is refused before
  anything is spent.
- **A weaker disruption never shortens a stronger one.** The strength and the time each keep their larger value.
- **An EMP is both at once.** Its time is the time of the boost block and of the timed lock, and it is not extended by a
  stabilising delay.

#### Jammers

A jammer is a tower that never moves and never fires. Its field is a circle, drawn as a ring of crawling amber dashes.

- **A lit field locks you.** Standing in it, you are locked. When you leave, the lock stays for a stabilising delay and
  then lifts. When two fields overlap, the longer delay of the two counts, so leaving only the inner one starts no delay.
- **Three kinds.** The **local jammer** is the plain one: always lit, medium field. The **sector jammer** is much larger
  and stands in open space only; it is never part of an Assault level. The **pulsed jammer** switches its field on and off
  in a rhythm: a flickering warning, then lit, then quiet. The warning and the quiet time count as outside.
- **Killing the tower frees you,** after the delay.
- **Enemy ships fly through a field as through empty space.** It never changes their paths.
- **An EMP switches a jammer off for its time.** The field goes dark and the tower stays shootable. A pulsed field's
  rhythm keeps running underneath.

Values of each kind are in the [Jamming Structure](../../../assault/scenes/enemies/jamming_structure/ENEMY.md#stats)
document.

#### Guided rockets in a jamming field

Inside a lit field **every** guided rocket flies straight: yours, theirs, pursuit bombs and torpedoes. A rocket that
leaves the field steers again while its guidance time lasts. A bullet does not care about a field.

- Your own homing rockets cannot be hijacked while they are in a field either.
- A Missile Corvette, and every rocket battery on a turret, a Heavy Gunship, a Carrier or a Dreadnought, fires dumb rockets
  while you stand in a field. A rocket it was ordered to fire in a certain way keeps that order.
- A cluster rocket still aims its fan at the predicted point, only its steering is off.

#### The turret link

A turret group may have a jammer as a member. While that jammer is lit, every turret of the group reloads faster; two
lit jammers never multiply. Killing the jammer ends the bonus and stuns every member that answers EMP (turrets,
emplacements, shield generators; never another tower, never a laser fence) for a short time. A group that has gone dark
(its reactor is dead) is not stunned, and a tower that only drifts out of an Assault level without dying is forgotten, with
no stun. The tower draws a pale amber line to every turret it helps while the link is on.

#### EMP on enemies

An EMP **stops** a ship that answers it. It halts at once, fires nothing, decides nothing and shows blue-white static
round the hull. **It can still be shot.** A second EMP only extends the window; the longest one counts.

- **Who answers.** Every ship that thinks and moves for itself, and every ship on a drawn route. Some structures answer
  it on purpose: turrets and emplacements, the posts of a laser fence, shield generators and jammers. A ship that is a
  fixed lump with no brain, a Power Source, does not answer. A Bonus Drone answers when it flies a route, and in a mission it
  always does; only a drone placed by a test, with no route, does not.
- **Engagement time stops.** A ship's time to fight in Assault does not run during the window.
- **A ship on a route** stops on its route. Its running action is cancelled, the route clock is held, and the route goes
  on when the EMP ends.
- **What stops with it.** A turret lowers its guns and a warning it was showing never lands; a shield generator's bubbles
  lapse and come back after the window; a laser fence goes dark as a whole when one post is hit, and lights again with a
  fresh warning; a pair of twin drones is released and its beam goes out; a Laser Tender drops a launch it was showing; a
  jammer goes dark.
- **The big ships take a fraction.** The Space Fortress and the Dreadnought take a share of any EMP time, and nothing at all
  while they are dying.
- **A guided rocket caught by an EMP** flies straight for the rest of its life, and still explodes.

> **Undecided:** the EMP Blast module switches off an enemy that does not answer EMP completely, so it cannot be hit for
> the blast's duration. In the game that is only the Power Source. Whether it should stay tangible like the others is open
> (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

> **Undecided:** a Ram Corvette is immune to the EMP Blast, but an EMP zone and a placed EMP mine stun it. Whether the
> immunity should hold against them as well is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### Where an EMP comes from

| Source | Reaches | Who it stuns |
|---|---|---|
| **EMP Blast** (your ship module) | Every enemy in the level, wherever it is. Asteroids and Ram Corvettes are immune. You are never hit. | Enemies only. |
| **EMP mine laid by an enemy** | Whoever is inside its ring. | You and guided rockets. Never an enemy. |
| **EMP mine in a minefield** | Whoever is inside its ring. | You, enemies (the Ram Corvette too) and guided rockets of both sides. |
| **EMP zone** | Whoever is inside it at each pulse. | You, enemies (the Ram Corvette too) and guided rockets of both sides. |

The pulse mine is not an EMP: it only weakens boosts, in a ring round it. Armour and shields do not stop any of this,
because none of it is damage. EMP Blast cannot be pressed while you are locked, so you press it from outside a field.

No EMP source and no sector jammer is ever part of an Assault level; the layout lint refuses them. The hub places
an EMP zone, a sector jammer and a pulsed jammer.

#### Hijacked rockets

The Hacker Frigate turns your **homing** rockets against you.

1. **The charge.** The frigate shows a yellow light and unfolds its dish. Any damage to it, an EMP, losing sight of you
   or running out of its Assault time cancels the pulse.
2. **The pulse.** The light turns white. Control darts fly from the frigate to the homing rockets near it that it can
   see, at most three per pulse. A dart that misses still counts. Asteroids and wrecks block its sight; enemy bodies do not.
3. **The claim.** A rocket a dart reaches turns amber, grows a short tether to the frigate and flies back at you. A rocket
   is claimed at most once, and not while it is in a jamming field.
4. **The danger.** After a short moment the rocket explodes beside you for a little damage, never the full rocket hit.
   Against an enemy it still deals its full damage, so you can lure it into another ship.

A hijacked rocket ends in one of these ways: you shoot it down with a bullet, you turn out of its way until it gives up, you
lure it into an enemy, it runs out of time, or **you kill the Hacker**, which makes every rocket it claimed fizzle at
once. A rocket never hits another rocket of yours.

The straight **Missiles Barrage** cannot be hijacked. The frigate only pulses at a player within its range and in sight. A
Hacker Frigate on Very Hard, and always the Hacker Disruptor, also lock your abilities when a pulse ends. Where the
Disruptor goes in a mission is the owner's choice: it is placed nowhere today.

### States

| System | States | What moves it |
|---|---|---|
| Ability lock | Unlocked → Locked (in a field, or a timed lock) → Stabilising (only after a field) → Unlocked | Entering a lit field; the end of a timed lock; the end of the delay |
| Boost disruption | Normal → Disrupted → Normal | A disruption arriving; its time running out |
| EMP on you | Clear → Disrupted → Clear | An EMP arriving; its time running out |
| EMP on an enemy | Free → Stopped → Free | An EMP arriving; its window running out |
| Jammer field | Lit; or, when pulsed: Warning → Lit → Quiet | Its rhythm; an EMP switches it off |
| A rocket | Guided → Straight (in a field, or after an EMP) · Guided → Hijacked → Gone | A field; an EMP; a dart; a hit; time |

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Hazards | A jamming field and an EMP zone are hazards, drawn as rings; enemies do not steer round a jammer. | [hazards](hazards.md) |
| Projectiles | A guided rocket flies straight in a field. A bullet is never affected. | [projectiles](projectiles.md) |
| Health and armour | None of this is damage. Shields, armour and plates do not stop it. | [health and armour](health_and_armour.md) |
| Turret groups | A lit jammer in a group speeds up its guns; killing it stuns the group. | [Turret group](../../../assault/scenes/structures/turret_group/STRUCTURE.md) |
| Mines | The pulse mine weakens boosts; the EMP mine is an EMP. | [mines](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md) |
| Enemy brains | An EMP stops a brain; the engagement time stops with it. | [enemy behaviour](enemy_behaviour.md) |
| Route ships | An EMP holds the route clock and the running action. | [enemy_routes.md](enemy_routes.md#jamming) |
| Difficulty | Harder settings make the turret link stronger and give the Hacker Frigate its lock. | [difficulty.md](difficulty.md) |

## Stats

| Property | Value | Setting |
|---|---|---|
| Boost efficiency below which a boost is refused | 15 % | `PlayerBase.MIN_BOOST_EFFICIENCY` |
| What a strength of 60 % (the pulse mine) leaves: efficiency 40 % | Shift boost 532 px/s, dash 248 px/s, warp blink 48 px of 120 | `apply_boost_disruption()`, `disrupted_speed()` |
| Every lock and EMP clock | counts down by `delta`, ends at 1e-6 s or less | `LOCK_CLOCK_EPSILON`, `EMP_CLOCK_EPSILON` |
| A timed lock: Hacker Disruptor | 1.5 s | [Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md#stats) |
| A timed lock: Hacker Frigate | 0 s on Easy, Normal and Hard, 1.0 s on Very Hard | [Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md#stats) |
| Share of an EMP window the Space Fortress and the Dreadnought take | 40 % | `emp_factor` |

**Where an EMP or a disruption comes from, side by side:**

| Source | Seconds | Strength / radius | Setting |
|---|---|---|---|
| EMP Blast | 5.0 (cooldown 15) | the whole level | `emp_blast_module.gd` `_STUN_DURATION`, `_COOLDOWN` |
| EMP mine | 2.0 | radius 190 | `emp_mine.tscn` `emp_seconds`, `emp_radius` |
| EMP zone | 2.0, a pulse every 6 s | radius 260 | `emp_zone.tscn` `emp_seconds`; [EMP Zone](../../../assault/scenes/hazards/emp_zone/HAZARD.md) |
| Pulse mine (boost disruption only) | 2.5 | strength 60 %, radius 170 | `pulse_mine.tscn` `disrupt_seconds`, `disrupt_strength`, `pulse_radius` |
| Jammer: stabilising delay | 0.75 s (sector 1.25 s) | radius 240, sector 640, pulsed 300 | [Jamming Structure](../../../assault/scenes/enemies/jamming_structure/ENEMY.md#stats) |

**Hijacked rocket** (set on the homing rocket scene `homing_missile.tscn`): flies at 380 px/s after easing from 500 over
0.5 s, turns at 1.6 rad/s, lasts 2.5 s, arms after 0.25 s and once it is 60 px from you, explodes for 18 damage in a radius
of 40 px (100 against an enemy), and is shot down by one bullet. The darts and the claim reach (650 px, at most three) are
in the [Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md) document.

## Implementation

### Owner scripts

`global/entities/player_base.gd` (the ability lock, the boost disruption and the EMP on the player),
`global/components/emp_pulse.gd` (the one EMP entry point and its targets), `global/components/seeking_ordnance.gd` (the
retarget contract), `assault/scenes/enemies/base_enemy.gd` (`answers_emp()`, `apply_emp()`, the window),
`assault/scenes/enemies/jamming_structure/jamming_structure.gd`, `assault/scenes/enemies/hacker_frigate/`,
`assault/scenes/hazards/emp_zone/emp_zone.gd`, `assault/scenes/projectiles/missiles/homing/homing_missile.gd`, and
`global/ship_modules/emp_blast_module.gd`. How they work:
[global_hazards.md](../../architecture/modules/global_hazards.md#boost-disruption) (*Boost disruption*, *EMP*, *Ability lock*,
*Lock tells*, *Seeking ordnance*) and [global_combat.md](../../architecture/modules/global_combat.md).

### Traps

- Every lock and EMP clock counts with `x -= delta` and ends at `x <= 1e-6`, so a test counts ticks, not seconds.
- A jammer in the hub is a child of `EnemyContainer`, never of `TacticalSpace`: the hub's clearance sweeps would read it as a
  body with no radius and skip its field.
- A brain that owns a beam overrides `on_emp_started()`, or a lit beam hangs frozen through the window.
- No EMP source and no sector jammer in an Assault level: layout lint L13.

### Who uses it

Assault and Open Space. The player's ships read the lock in `_input`; the sub-weapon state asks the same question.

### Tests

`tests/integration/test_player_ability_lock.gd`, `test_player_ability_lock_tells.gd`, `test_player_boost_disruption.gd`,
`test_enemy_emp.gd`, `test_emp_blast_module.gd`, `test_emp_zone.gd`, `test_jamming_structure.gd`, `test_jammer_link.gd`,
`test_seeking_ordnance.gd`, `test_hijack_pulse.gd`, `test_hacker_frigate.gd` and `tests/unit/test_emp_pulse.gd`.
