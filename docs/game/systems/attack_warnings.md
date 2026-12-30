# Attack warnings — the lights, lines and blinks that announce an attack

**Status:** Implemented

An enemy that is about to hurt you shows it first: a small light on the ship, and for some attacks a line, a ring, a lane or a
blinking circle on the ground. The colour of the light tells you how much time you have left, and white tells you the attack
can no longer follow you.

**Concepts:** [difficulty](difficulty.md) (how much longer or shorter a warning gets) ·
[energy beams](../../../assault/scenes/projectiles/enemy_beams/BEAMS.md) ·
[mines](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md) ·
[enemy rockets](../../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md)

**On this page:** [The light](#the-light) · [Colours](#colours) · [Who shows no light](#who-shows-no-light) ·
[Other signs](#other-signs) · [Difficulty](#difficulty) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

#### The light

Every enemy ship that attacks wears one small light on its hull. The light is the only thing that changes colour with the
ship's intent: the hull itself is never tinted. A large ship has a light on each of its guns, engines, hangars and cores, so
you can read each part separately. A light is never hidden under the ship's own art.

When an enemy that was idling notices you, its light blinks yellow once, briefly. That blink is a "seen you", not a threat, and
the light then returns to what it showed before.

A light is never a lie in one direction: a gun that is blocked by cover, or held back, shows no red. If a ship's light is red,
something it carries can hit you now.

#### Colours

| Colour | Meaning | Shown by |
|---|---|---|
| Dark (no light) | Harmless, unpowered or destroyed | an enemy that is idling, resting, or dead |
| Yellow | Winding up: the attack is coming and may still follow you | gun, beam, dash and door wind-ups; the blink of noticing you |
| Red | The threat is live: it is firing or can fire now. On a jamming tower: the field is on | Fighter, Gatling Interceptor, Missile Corvette, Bomber, Mine Layer, Heavy Gunship, Carrier, Twin-Laser Drones, turrets, laser fences and the jamming towers, for as long as their weapon is live |
| White | The aim is frozen: where it is pointing now is where it will go, so move now | a dash or lunge at the moment it locks (Razor Drone, Swarm Drone), the Ram Corvette's frozen wind-up and its whole charge, the Sniper's lock, a turret whose lance has committed, the Carrier's and the Dreadnought's ram |
| Orange | Overheated, or a reactor close to failure | the Heavy Gunship while it vents, a boss core near its end, and the Carrier's core once it is overloaded |
| Cyan | It is feeding a shield | the Shield Generator and the shield generators of the Space Fortress and the Dreadnought |

White is rarer than the colours before it on purpose. It appears from the moment the attack's direction can no longer change,
never earlier. A fake attack, such as a Razor Drone's feint, only ever goes yellow. Guns that keep aiming while they fire, such
as the Fighter's, the Gatling Interceptor's and the Missile Corvette's, go yellow and then red, and never white.

A dash along a drawn route and a Swarm Drone's lunge show white at the start and then turn red for the rest of the flight. A beam's own drawn line is its lock cue: the
ship's light stays yellow while the line is drawn, and the line turns white when a lance commits.

**Two exceptions** show white although nothing is being aimed, and they are left as they are:

- An explosive wreck's burning fuse blinks white and yellow: "about to explode".
- The Hacker Frigate (and its Disruptor variant) shows white for the whole of its pulse: "the pulse is out" ([its length is on the Hacker Frigate page](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md#stats)).

Cyan on a hull, in a cockpit or on a sprite is only paint. A shield you can shoot at is always drawn as a ring, an arc or a
bubble, never as a light.

#### Who shows no light

Some ships have no light on the hull, each for its own reason:

- The Power Source: its glow is the sign.
- The Bonus Drone: it never attacks.
- The Support Ship: its projector and tether are the sign, and it has no attack.
- The Space Fortress and the Dreadnought: the **hull** has no light, but their parts do, and those lights are the warning.
  These two bosses do warn, with the lights of their guns, engines, generators and cores.

#### Other signs

The light is not the only warning. Some attacks add a sign in the world, and the rule is the same: it appears before the
attack can hurt.

| Sign | What it announces |
|---|---|
| A thin yellow line from an emitter | A beam. The line follows the path the beam will take and turns white when the beam locks. |
| A faint ring outline | A pulse ring, drawn at the size it will reach. |
| A marked lane | A capital ship's ram. |
| A blinking circle | A mine that has been set off, a bomb or a warhead rocket: the circle shows the size of the blast. |
| Opening doors | A bay or hangar about to release a bomb or ships. The doors open before the launch, with a yellow light. |

#### Difficulty

Warnings get longer on Easy and shorter on Hard and Very Hard, but they never vanish: the shortest warning any ship gives still
lasts long enough to react to. The factors are on [difficulty](difficulty.md).

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Difficulty | The length of every wind-up scales with the setting, down to a floor. | [difficulty.md](difficulty.md) |
| Beams | A beam's line is its own warning, and its owner's light stays yellow. | [BEAMS.md](../../../assault/scenes/projectiles/enemy_beams/BEAMS.md) |
| Mines, bombs and rockets | The blinking circle is the sign; the blast size follows the circle. | [MINES.md](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md), [ROCKETS.md](../../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md) |
| Noticing and engagement | The yellow blink marks the moment an idle enemy notices you. | [enemy behaviour](enemy_behaviour.md) |
| Shields | Cyan on a ship marks a shield it is feeding. | [health and armour](health_and_armour.md) |
| Large ships | Each destructible part carries its own light. | [destructible parts](destructible_parts.md), [boss phases](boss_phases.md) |

## Stats

| Property | Value | Setting |
|---|---|---|
| Opacity of every light | at most 0.85, so a projectile stays the most vivid thing on screen | `StateLight.MAX_ALPHA` |
| Blink when an enemy notices you | 0.15 s of yellow | `StateLight.BLINK_SECONDS` |
| Light size on a hull up to 40 px / up to 120 px / above | scale 1.0 / 1.5 / 2.0 | set per scene |
| Route dash: white before red | 0.15 s | `RouteDash.COMMIT_LIGHT_SECONDS` |
| Explosive wreck fuse blink | every 0.1 s, white and yellow | `Wreck.FUSE_BLINK` |
| Warning length by difficulty, Easy / Normal / Hard / Very Hard | × 1.3 / 1.0 / 0.85 / 0.8 | `EnemyDifficulty.FACTORS[&"telegraph"]` |
| Shortest warning | 0.25 s, or the ship's own value when that is shorter | `EnemyDifficulty.GLOBAL_FLOORS[&"telegraph"]` |

Warning times of one weapon (a beam's 0.9 s line, a pulse ring's 0.8 s outline) stay with that weapon's document, and so do the white moment before a Swarm Drone's lunge turns red ([Swarm Drone](../../../assault/scenes/enemies/swarm_drone/ENEMY.md#stats)) and the Hacker Frigate's white pulse ([Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md#stats)).

## Implementation

### Owner scripts

- `global/components/state_light.gd` (`StateLight`): the light and its six states. Code description:
  [global_enemy_ai.md](../../architecture/modules/global_enemy_ai.md#statelight).
- `global/components/attack_controller.gd` (`AttackController`): the timer that fires a pattern; the telegraph before a shot is
  the brain's, not the controller's. See [global_enemy_ai.md](../../architecture/modules/global_enemy_ai.md#attackcontroller).
- Each brain sets its own light in its phase changes (`_set_light()`); a wreck sets its fuse light itself.

### Tests

`tests/unit/test_state_light.gd` (states, colours, the blink, the opacity cap); `tests/integration/test_state_light_sizes.gd`
(the size classes, the ships without a light and the reason, a light never under opaque art); each brain's own test pins its
light per phase.
