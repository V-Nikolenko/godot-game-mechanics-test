# Wrecks and cover — what a dead hull leaves, and what each kind of cover blocks

**Status:** Implemented

A ship that dies can leave its hull behind as a wreck. A wreck, a placed derelict and an asteroid are **cover**: they stop
bodies and block sight, and most shots die on them. Drifting scrap is the opposite: it blocks nothing and hurts on touch.
Both sides use cover, so you can hide behind a wreck and the enemy can hide from you.

**Concepts:** [hazards](hazards.md) (what a blast does to a big hull, who is spared a wreck's blast, how enemies steer
round a wreck) · [projectiles](projectiles.md) (who can hit whom, the [Mining Laser](projectiles.md#the-mining-laser)) ·
[health and armour](health_and_armour.md) · [enemy roster](../../enemy-roster.md#hazard-profile-and-wrecks) (the chance of
a wreck per ship) · [Wreck, structures and debris](../../../assault/scenes/hazards/wreck/HAZARD.md) (values and pieces) ·
[enemy behaviour](enemy_behaviour.md)

**On this page:** [What leaves a wreck](#what-leaves-a-wreck) · [What each kind of cover blocks](#what-each-kind-of-cover-blocks) ·
[Wrecks](#wrecks) · [Hull pieces of the heavy ships](#hull-pieces-of-the-heavy-ships) ·
[Explosive wrecks](#explosive-wrecks) · [Scrap](#scrap) · [The heavy ships crush wrecks](#the-heavy-ships-crush-wrecks) ·
[Who uses cover](#who-uses-cover) · [Guns that hold fire](#guns-that-hold-fire) ·
[Guided rockets go round cover](#guided-rockets-go-round-cover) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

#### What leaves a wreck

- **A dying ship may leave one.** Each kind of ship has its own chance and its own size of wreck. The table is in the
  [enemy roster](../../enemy-roster.md#hazard-profile-and-wrecks). Drones with a chance of nothing leave none, and a
  ship without a brain leaves none either. The roll is made once, at the moment of death.
- **Only a level that has a place for it gets wrecks.** A level or hub without a place for hazards gets none, and a ship
  that dies there draws nothing.
- **A wreck keeps drifting.** It carries on with a quarter of the speed its ship had. In Assault it then falls down the
  screen until it leaves the world. In Open Space it floats on and fades out after a while.
- **There is a limit.** Only a few wrecks stay at once. When one more arrives, the oldest fades. The hull pieces of one
  ship count together as one wreck. The limit is lower in Assault than in Open Space.
- **A wreck is not an enemy.** It is never scored, never a target for a homing rocket, and a level section does not wait
  for it to go. It is a hazard that enemies steer round.
- **Placed derelicts are the same kind of cover.** A satellite, a cargo platform or a station module placed by a level
  works like a wreck, is tougher and never fades.
- **Bomber and Missile Corvette** leave an [explosive wreck](#explosive-wrecks) in half of their wrecks.
- **The four heavy ships leave pieces of hull** instead of one wreck: see [below](#hull-pieces-of-the-heavy-ships).

#### What each kind of cover blocks

Four things can lie in the way. A wreck here also means a placed derelict, and a hull piece once it has turned solid.

| What | Wreck | Asteroid | Hull piece, still faint | Scrap |
|---|---|---|---|---|
| **Ships** (the body) | stops them | stops them | pass | pass |
| **Sight** | blocks it | blocks it | pass | pass |
| **Your bullet** | stops there and hurts it | a small one is hurt; a big one only uses the bullet up | passes | passes |
| **Sniper Shot** | stops there and hurts it in full | stops there, no damage | passes | passes |
| **[Mining Laser](projectiles.md#the-mining-laser)** | stops there when the wreck is the first body in the line; the wreck is not hurt | stops there when the rock is the first body in the line; the rock is not hurt | passes | passes |
| **Enemy round** | stops there, no damage | passes | passes | passes |
| **Enemy beam** | stops there | stops there, and the rock is hurt | passes | passes |
| **Guided enemy rocket** | goes round it, except on Easy and except when you hug the cover | goes round it, on the same terms | passes | passes |
| **Plain enemy rocket, submunition** | bursts on it | bursts on it | passes | passes |

- The Mining Laser stops at the **first body in its line**. Behind a turret or a Heavy Gunship it passes over that body,
  so a wreck behind them does not stop it. Read the whole rule on [projectiles](projectiles.md#the-mining-laser).
- A bomb and a torpedo are not stopped by any of these: they fly on through cover.
- A field is not cover: it blocks no sight and no shot (see [hazards](hazards.md#how-a-field-acts)).

#### Wrecks

- **Cover for both sides.** A wreck stops every ship, blocks sight, and takes hits from your bullets, your rockets and
  enemy rockets. Enemy rounds and beams die on it and do not hurt it.
- **A still wreck does not hurt.** A ship that flies into one just stops against it.
- **A drifting wreck hurts once.** It does so only a moment after it appeared, so a wreck born beside you does not hurt
  at once. After that single hit it holds still instead of pushing into the ship, and goes on when the way is clear.
- **You can break one with guns or rockets, not with the Mining Laser.** The laser stops at it and leaves it whole, so
  a wreck in front of an enemy is cover from your laser too.
- **A wreck can fade out of play.** It slips away without a blast, takes no damage while it does and is no longer cover.

#### Hull pieces of the heavy ships

The broken hull of the Heavy Gunship, the Carrier, the Space Fortress or the Dreadnought is one to three large pieces. Each
piece is an ordinary wreck once it is solid, so all the rules above hold for it.

- **Who leaves them.** The Heavy Gunship and the Carrier leave theirs by chance, the Space Fortress and the Dreadnought
  always, at the end of their death sequence. A boss that is freed without dying leaves nothing, and a destroyed part of a
  living hull is not a wreck.
- **A piece starts as a faint ghost.** It drifts and ships steer round it, but it blocks no ship, no sight and no shot,
  takes no damage and hurts nobody. Nobody uses it as cover yet.
- **It turns solid for good** when no ship is within a few pixels of it, and from then on it is cover.
- **Pieces of one hull sit apart** and fade together, so there is always a gap between them wide enough for your ship.
- **They fall in Assault**, so a fighter that stays where the hull was is run into by the piece behind it.

#### Explosive wrecks

- It is cover until it goes off, and a ship may use it as cover, too.
- **It goes off** when it is shot dead, or a moment after a ship touches it. Once lit, the fuse burns on even if the ship
  flies away. Nothing is lit by a ship that merely bumps a still wreck.
- **The blast hurts both sides**, you and every enemy near enough, and leaves a burning reactor field where it was. It
  does not touch asteroids or other wrecks, so wrecks do not set each other off, and a shield on an enemy does not absorb
  it. How it is counted for a big hull and who is spared: [hazards](hazards.md#big-ships).

#### Scrap

Drifting scrap is no cover. Ships fly into it, and sight and shots pass it. It hurts whatever ship it touches, however
slowly it drifts, and fades after a while. A broken plate of a Ram Corvette throws scrap that hurts harder than ordinary
scrap, and it does not hurt the Ram that threw it until it has moved clear.

#### The heavy ships crush wrecks

The Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought break any wreck their hull touches. A broken
wreck dies as if shot dead: an explosive one goes off, and its blast is counted like any blast on a big hull ([hazards](hazards.md#big-ships)).

- **A wreck a ship left** is always crushed, the pieces of another heavy ship included.
- **A placed derelict** is crushed only while the hull is ramming: a boosting Heavy Gunship, a charging Carrier or
  Dreadnought. The Space Fortress never crushes one, and in Assault the Carrier has no ram.
- **Not while the ship is dying**, and not while it flies a level's route.
- **A faint hull piece is not crushed.**
- **Crushing costs the ship nothing.** The hulls of the Carrier, the Space Fortress and the Dreadnought are not solid: ships
  pass through them. The hull of the Heavy Gunship is solid, and your ship stops against it.

#### Who uses cover

- **The Sniper** fires from behind a wreck, and only when it can see you.
- **A solo Fighter, or the lead of a squad,** waits behind a wreck before it makes its pass.
- **A nearly dead Heavy Gunship** boosts to a spot behind a wreck, and its guns fall silent there. On Easy it boosts
  straight away.
- **A Support Ship** repairs and shields its ward only when it has a clear line to it.
- **One ship at a time.** A wreck used as cover is claimed, so a second ship picks another or none.
- A ship does not steer round the cover it is using: the cover is its destination.

#### Guns that hold fire

A gun that needs a clear line does not fire when a wreck or an asteroid lies in its way, and fires again when the way is clear.

- **Hold fire behind cover:** the Sniper, the Hacker Frigate's pulse, the Laser Tender's launch of its drones, and every
  ordinary turret gun and beam on a turret, a Heavy Gunship, a Carrier, a Space Fortress or a Dreadnought. Each gun checks
  its **own** line from its own muzzle, so one gun may fire while the one beside it is covered.
- **Fire anyway:** rocket batteries and torpedo tubes. Their ordnance steers, or flies on through cover.
- **A ship on a level's route fires its cues whatever stands in the way.**

#### Guided rockets go round cover

- A guided rocket that has a wreck or an asteroid between itself and its aim turns round it, on the side it picked first
  and kept for its whole life.
- **Hugging cover works.** When you stay close to the edge of the cover, the rocket does not go round it. It flies
  straight at you and bursts on the cover.
- **On Easy no rocket goes round cover**, so cover always protects you.
- A plain rocket and a submunition never steer: cover stops them.
- A launcher that mixes kinds swaps a plain rocket for a guided one when cover blocks the line, but not on Easy.

> **Undecided:** allied fighters take no blast from an exploding wreck, although a drifting wreck and an enemy beam can
> hurt them. This is the same open point as under [Hull stress](hazards.md#hull-stress).

### States

A wreck has three states. **Ghost**, only for a hull piece: faint, blocks nothing, solid for good once no ship is on it.
**Solid**: cover, as above. **Gone**: fading out, or crushed, or shot dead, or exploded. An explosive wreck is also
**lit** once its fuse has started.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Hazards | A wreck is a hazard: enemies steer round it. Its blast counts from a big hull's edge and spares allies. | [hazards](hazards.md) |
| Projectiles | Who can hit a wreck and what stops at it. | [projectiles](projectiles.md) |
| Armour and plates | A blast is deflected by a plated Ram Corvette. Crushing costs a hull nothing. | [health and armour](health_and_armour.md) |
| Enemy brains | Cover is a place to fire from, and a reason to hold fire. | [enemy behaviour](enemy_behaviour.md) |
| Destructible parts | A destroyed part of a living hull leaves no wreck. | [destructible parts](destructible_parts.md) |
| Level routes | A route ship fires its cues past cover and is not steered round wrecks. | [enemy_routes.md](enemy_routes.md#attacking-at-marked-points) |

## Stats

| Property | Value | Setting |
|---|---|---|
| Speed a wreck inherits from its ship | 25 % | `WRECK_INHERIT` in `base_enemy.gd` |
| Wrecks alive at once: Assault / Open Space | 4 / 8 | `CAP_ASSAULT`, `CAP_OPEN_SPACE` in `wreck.gd` |
| Assault fall speed | 60 px/s | `assault_drift` |
| Open Space life, fade | 40 s, the last 2 s | `lifetime`, `lifetime_fade` |
| Drifting wreck: damage / delay before it can hurt | 10 / 0.6 s | `contact_damage`, `contact_arm_delay` |
| Ghost turns solid when no ship is nearer than | 8 px | `CLEAR_MARGIN` |
| Explosive wreck: fuse / reach / damage | 1.0 s / 110 px / 25 | `fuse`, `blast_radius`, `blast_damage` |
| Guided rocket does not go round cover when you are within | 90 px of its edge | `CoverDetour.HUG_RANGE` |

The size, life, hit points and radius of each wreck and piece are in
[the wreck's document](../../../assault/scenes/hazards/wreck/HAZARD.md). The chance of a wreck per ship is only in the
[enemy roster](../../enemy-roster.md#hazard-profile-and-wrecks).

## Implementation

### Owner scripts

`assault/scenes/hazards/wreck/wreck.gd` (the wreck, its answers to sight, rounds and the Sniper Shot, its crush),
`debris_fragment.gd` (scrap), `wreck_scenes.gd` (which scene, and the hull pieces), `global/components/hull_crusher.gd`
(the crush), `global/enemy_ai/line_of_sight.gd` and `cover_detour.gd` (sight and the detour), and
`assault/scenes/enemies/base_enemy.gd` (the roll at death). How they work:
[global_enemy_ai.md](../../architecture/modules/global_enemy_ai.md#target-and-line-of-sight),
[going round cover](../../architecture/modules/global_enemy_ai.md#going-round-cover),
[global_hazards.md](../../architecture/modules/global_hazards.md#hull-crushing) and
[assault.md](../../architecture/modules/assault.md#hazards).

### Who uses it

Assault and Open Space. Every enemy with a brain rolls for a wreck. Enemy brains, turret mounts, rockets and beams ask
the same line-of-sight rule.

### Traps

- A wreck kept inside a heavy hull is crushed, so a test frees the crusher.
- With no `HazardContainer`, or a chance of 0, nothing is drawn from the random numbers.
- Each gun checks its own line. `line_clear()` is never asked in `tick()`, so a route cue always fires.
- Sight tests wait a physics frame after placing bodies.

### Tests

`tests/integration/test_wreck.gd` (cover, contact, ghost, crush), `test_wreck_spawning.gd` (the roll, the cap, hull pieces),
`test_heavy_hazards.gd` (blasts on big hulls), `tests/unit/test_cover_detour.gd` and the cover rows of
`tests/integration/test_enemy_rockets.gd`.
