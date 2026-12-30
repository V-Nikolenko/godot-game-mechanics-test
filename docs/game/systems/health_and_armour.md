# Health, armour and shields — what happens when a ship is hit

**Status:** Implemented

A hit passes through a fixed order of defences before it costs hull, and an enemy's armour or shield decides whether
your shot is used up, flies on or does damage. To fight well, learn which of your shots an enemy refuses, which it
swallows, and which go straight past its defences.

**Concepts:** [Projectiles](projectiles.md) (what reaches a target) · [Destructible parts](destructible_parts.md) (the parts of large enemies) ·
[Ship modules](../../../global/ship_modules/SHIP_MODULES.md) ·
[Enemy roster](../../enemy-roster.md)

**On this page:** [When you are hit](#when-you-are-hit) · [Shield charges](#shield-charges) ·
[Temporary health](#temporary-health) · [The moment after a hit](#the-moment-after-a-hit) ·
[The sideways roll](#the-sideways-roll) · [When the hull is gone](#when-the-hull-is-gone) ·
[Enemy health and smoke](#enemy-health-and-smoke) · [Damage types](#damage-types) ·
[Deflection and breakable plates](#deflection-and-breakable-plates) · [Enemy shields](#enemy-shields) ·
[Generator bubbles](#generator-bubbles) · [What goes past a shield](#what-goes-past-a-shield) ·
[Contact damage](#contact-damage) · [Contact modes](#contact-modes) · [Racers](#racers) ·
[Interactions](#interactions) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

#### When you are hit

Both of your ships, the Assault fighter and the Open Space ship, take a hit in the same order. The first step that
stops the hit ends it:

1. **The moment after a hit.** A hit that arrives inside the short window after your last hit is ignored completely.
2. **A shield charge.** One charge takes one whole hit, however large it is. A level laser that would kill you outright
   costs one charge. Temporary charges go first, then permanent ones.
3. **Temporary health.** It drains first and only the overflow goes on.
4. **The hull.** What is left is taken from your hull.

Damage reduction (the Armour Plating module, a Parry, the Boost Drive while it burns) is worked out before step 3. It
shrinks the hit that temporary health and the hull see, so it spares temporary health too. It never saves a charge: a
Parry with a charge up still loses the charge, and the boost's protection does not stop a charge being spent first.

> **Undecided:** the code works out damage reduction before temporary health, so it spares that too. A comment in the
> ship's code and the [Ship modules](../../../global/ship_modules/SHIP_MODULES.md) page say reduction applies only when
> the hull takes the hit. Whether the reduction should apply to temporary health is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

> **Undecided:** the menu text of the Parry says it negates all incoming damage. A shield charge is spent first, so a
> parried hit still costs a charge while one is up. Whether a Parry should spare the charge is open (see
> [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

Overclock turns your own gun against you: every shot fired when the gun is already at full heat costs the ship a small
hit, through the same order.

#### Shield charges

Charges are not hit points. Each one absorbs a whole hit and then is gone. You carry **permanent** charges, as many as
your ship upgrades give you, and **temporary** ones that pickups add on top, up to a cap. Temporary charges are not
refilled.

One permanent charge comes back after a spell without losing a charge. Losing a charge restarts that wait; a hit on the
hull does not.

> **Undecided:** only losing a charge restarts the wait for the next one. A hit on the hull does not, although the
> header of the shield's code says charges return after a time without damage. Whether a hull hit should restart the
> wait is open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

Two modules empty every charge by choice, Shield Overload and Final Resort; see
[Ship modules](../../../global/ship_modules/SHIP_MODULES.md).

#### Temporary health

A pickup adds a stack of temporary health, worth half of your full hull, up to a cap of stacks. Damage drains it before
the hull and it never returns by itself.

#### The moment after a hit

Every hit you take starts a short window in which you cannot be hurt. This holds for a hit a shield charge or temporary
health swallowed as well: the window starts after every hit that gets through the first step, not only after hull
damage. Enemies have no such window; every hit that reaches an enemy counts.

#### The sideways roll

A sideways roll in Assault makes the ship untouchable by shots, blasts and contact while it lasts. A dash forward or
backward gives nothing, and neither does the Warp blink. The roll has no cooldown of its own. Things that deal damage
directly still hit a rolling ship: beams, level laser columns, a hull's stress burst and exploding wrecks.

#### When the hull is gone

In Assault, a hull at zero ends the mission with the game over screen. In Open Space, the ship explodes and the scene
reloads after a moment.

#### Enemy health and smoke

An enemy has a hull and nothing else by default: every hit it accepts costs hull, with no window and no charges. A
healthy ship that moves and is not built from parts shows dark smoke once its hull falls low, if its hull was large
enough to start with. Ships built from parts spark from their parts instead.

A Support Ship repairs a ward in steps, up to a total per ward. A Support Ship, a Carrier, a Space Fortress and a
Dreadnought cannot be repaired by one. A repair never flashes the ship.

#### Damage types

Every damage dealer has one of three types: **laser** (every bullet), **rocket** (rockets of both sides) and
**contact** (rams, blasts, rocks). Most targets accept all three. Three things care:

- **A Ram Corvette's plate** breaks on rockets of either side and on the Sniper Shot, and on nothing else.
- **A big asteroid** takes rockets only. A bullet that touches it does nothing and is used up.
- **Everything else** accepts every type.

#### Deflection and breakable plates

Armour does not make a ship's body smaller. A hull that is armoured **refuses** a hit, and a refused shot is not used
up: it flies on at full damage and keeps all its piercing. That is how you shoot *through* an armoured hull at the
plates or parts behind it. Guided rockets aim at the nearest live plate or open part rather than the hull.

- **Ram Corvette.** Its hull refuses everything while one of its plates lives, including direct hits such as a
  beam or a Plasma Nova. A plate breaks on a rocket or a Sniper Shot, and shrugs off anything else. A rocket is used up
  by the plate it breaks; a plate already broken takes nothing, so the next rocket of a volley flies on to the next
  plate. When the last plate breaks the hull is exposed and takes every hit.
- **Carrier, Space Fortress and Dreadnought.** Their hulls refuse every shot for the whole fight. Only their parts can
  be hurt (see [destructible parts](destructible_parts.md)).

A part that is locked or already wrecked also refuses; the shot flies on through it.

#### Enemy shields

A shield is a **temporary resource**, not a second hull. It is a cyan arc, or a bubble that covers all sides, that
eats hits coming from its side.

- **The shot is used up.** Unlike armour, a shield swallows the shot: a piercing bullet spends a pierce charge, the
  Sniper Shot passes on as through any target, a rocket bursts on it.
- **The breaking hit is absorbed whole.** What the hit has left over is not carried through.
- **Every absorbed hit restarts the wait** before the shield refills. A shield that is hit often never recovers.
- **A broken shield is down for a reboot**, then returns at full strength from the start of the next refill.
- **It absorbs nothing while its host is armoured, or its part locked.** A Ram's plates are never covered by a shield.
- **It covers one ship or one part.** A shield on a part protects that part only.

The Support Ship's ward, the Heavy Gunship's cannon, the Carrier's engines and hangars, the Space Fortress's sectors and
the Dreadnought's core and engines carry shields. A Carrier's bubbles are gone for good once the Carrier is under way. [Stats](#stats) compares the six.

#### Generator bubbles

A Shield Generator sustains a bubble on every other live enemy of its own turret group, except fence posts and any ship
that already carries a shield of its own: a Support Ship's ward is never displaced. The bubbles last only while the
generator is powered. When it dies, or loses power, every bubble lapses within a moment. Beams go through bubbles.

#### What goes past a shield

Anything that deals damage directly, without being a shot, is not swallowed by an enemy shield and is not turned away by a plate (a Ram Corvette's armoured hull still refuses it while one plate lives, see [Armour](#deflection-and-breakable-plates)): the Mining Laser, the
Plasma Nova, the Boost Drive's ram, the Warp landing, Shield Overload, enemy beams and rings, a hull's stress burst,
exploding wrecks and placed mines. See [Projectiles](projectiles.md).

#### Contact damage

Touching an enemy costs you its contact damage, **once per touch**: staying in contact does not repeat it. Your ship
deals nothing back by touching. The few things that hurt an enemy on contact are the Boost Drive (during the burn) and
the Warp landing, and an allied fighter's hull. No ship of yours has a ram box.

#### Contact modes

Each enemy has one way of being dangerous to touch:

| Mode | Who | What |
|---|---|---|
| None | Support Ship, Salvage Drone, every fixed structure. The Bonus Drone has no contact box at all | Harmless to touch |
| Collision | Fighter, Gatling Interceptor, Sniper, Bomber, Mine Layer, Missile Corvette, Hacker Frigate, Laser Tender, twin drones, Heavy Gunship | Always hurts |
| Ramming | Razor Drone | Hurts only in its dash |
| Explosive | Swarm Drone | Armed in its lunge: it hurts, bursts and dies; shot while armed it bursts too |
| Armour | Ram Corvette, Carrier, Space Fortress, Dreadnought | Hurts and **shoves** you; the Ram hurts only while it charges once its last plate is broken |

- An enemy flying a drawn route is armed for the whole route, so a rammer hurts on contact.
- An explosive enemy bursts when it dies armed, never when it dies unarmed. The burst hurts you.
- The shove does not move a ship that is boosting in Open Space: a boosting ship rams through.

#### Racers

A racer takes hits in a simpler order: a shield charge first, then the hull, with no window after a hit.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Player shots | Armour refuses and a shield swallows; piercing is kept on refusal and spent on a swallow | [Projectiles](projectiles.md#piercing) |
| Parts of a large enemy | Each part has its own hull, and may carry a shield | [destructible parts](destructible_parts.md#shields-on-parts) |
| Ship modules | Armour Plating, Parry, Overclock, Shield Overload, Boost Drive, Warp touch the order above | [Ship modules](../../../global/ship_modules/SHIP_MODULES.md) |
| Enemy beams, mines, wrecks | Deal damage directly and go past shields and plates | [Projectiles](projectiles.md) |
| Racers | Take hits through a charge, then the hull | [race](race.md#what-hurts) |

## Stats

Shared values, on Normal difficulty.

| Property | Value | Setting |
|---|---|---|
| Window after a hit | 0.5 s | `invincibility_sec` in `player_base.gd` |
| Hull of either player ship | 50 | `max_health` in `player_fighter.tscn`, `player_ship.tscn` |
| Permanent charges, at most | 5 | `MAX_SHIELDS` |
| Temporary charges, at most | 5 | `max_temporary` |
| Return of one permanent charge | 5 s | `REGEN_INTERVAL_SEC` |
| One stack of temporary health | half of the base hull | `add_stack(base_health)` |
| Stacks, at most | 5 | `MAX_STACKS` |
| Sideways roll | 0.6 s | `DashingTimer` in `player_fighter.tscn` |
| Self-damage of Overclock at full heat | 3 per shot | `weapon_state.gd` |
| Smoke on an enemy | at or below 35 % of its hull, if the hull was 40 or more | `SMOKE_HEALTH_RATIO`, `SMOKE_MIN_MAX_HEALTH` |
| Support Ship repair | in its own page | [Support Ship Stats](../../../assault/scenes/enemies/support_ship/ENEMY.md#stats) |
| Plates of a Ram Corvette | in its own page | [Ram Corvette Stats](../../../assault/scenes/enemies/ram_corvette/ENEMY.md#stats) |

The enemy shields compared. Capacity is what a shield absorbs before it breaks; wait is the pause after an absorbed hit
before it refills; refill is the time from empty to full; reboot is how long a broken shield stays down. A shield that sets nothing of its own waits 3.0 s, refills in 1.5 s and reboots after 4.0 s.

| Shield | Arc | Capacity | Wait / refill / reboot (s) | Setting |
|---|---|---|---|---|
| Support Ship ward | 110° (Assault 90°, in an escort 360°) | 40 | the default, set in [its page](../../../assault/scenes/enemies/support_ship/ENEMY.md#stats) | `support_ship_config.tres` |
| Heavy Gunship cannon | 120° | 60 | 2.0 / 4.0 / 5.0 | `heavy_gunship_config.tres` |
| Shield Generator bubble | 360° | 50 | 3.0 / 2.0 / 5.0 | `shield_generator_config.tres` |
| Carrier engines and hangars | 360° | 90 | 3.0 / 2.0 / 5.0 | `carrier_config.tres` |
| Space Fortress sector | 360° | 120 | 3.0 / 2.0 / 5.0 | `space_fortress_config.tres` |
| Dreadnought core and engines | 360° | 120 | 3.0 / 4.0 / 6.0 | `dreadnought_config.tres` |

The values of one enemy's contact damage and shove are in its own `ENEMY.md`.

## Implementation

### Owner scripts

- The player's order of defences: `PlayerBase._apply_damage()` in `global/entities/player_base.gd`, with `Shield`,
  `TempHealth` and `Health` from `global/components/`.
- What a target accepts and refuses: `HitBox`, `HurtBox`, `DefenseProfile`, `ArmorQuery`, `ArmorPlate`, `EnemyShield`.
- Contact: `ContactProfile` and `ContactBlast`.
- Saving temporary health: save the worth of one stack (`TempHealth.stack_hp`) and restore it with `restore(current, saved_stack_hp)`; never
  work it out as `max_temp / MAX_STACKS` (*Health* in the code description says why).
- Racers and generic ships: `DamageReaction`.

The code is described in [global_combat.md](../../architecture/modules/global_combat.md) (*Health*, *Hurtbox and hitbox*,
*Armour*, *Enemy shields*, *DefenseProfile*, *ContactProfile and ContactBlast*, *Shield*, *DamageReaction*) and, for the
shared enemy root, in [assault.md](../../architecture/modules/assault.md) → *BaseEnemy*.

### Tests

`tests/unit/test_hitbox_hurtbox.gd`, `test_enemy_shield.gd`, `tests/integration/test_armor_query.gd`,
`test_enemy_shield_hits.gd`, `test_ram_corvette.gd`, `test_contact_hitbox_geometry.gd`,
`test_enemy_contact_damage.gd`, `test_enemy_hurtbox_geometry.gd`. The sweeps every new enemy must pass are in
[tests/README.md](../../../tests/README.md#what-a-new-enemy-owes).
