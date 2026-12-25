# Research: hazards, line of sight and wrecks for the heavy ships and bosses (Phase 19)

Code facts and requirements (R1–R15) are in [`1-context.md`](1-context.md). *Judgement* marks a number or view with no source.
**Measured** marks a result from a throw-away engine probe or geometry run made for this research.

## Summary

- Part of this phase is already built. The guns of all four heavy ships hold fire when a wreck blocks the view, the Dreadnought and Heavy
  Gunship are pulled by wells, and beams stop at wrecks.
- What is missing is subtler than the epic text says: the sight check starts at the hull's centre instead of the gun, missiles do not curve
  around anything, and hazards cannot hurt a Carrier, Fortress or Dreadnought at all.
- The biggest new piece is the capital wreck. Its main danger is the player, who is often flying over the ship when it dies.
- Curving missiles work with today's turn rates: a prototype took Pursuit rockets from 0 to 40 out of 40 arriving past a wreck.
- Level 1's Gunships and Carrier fly fixed routes, so there only the damage, EMP, wreck and missile parts will be seen.
- Six questions need the owner; each has a default below.

## Scope check

| Scope item | Finding | Effect on scope |
|---|---|---|
| Hazard profiles, so a well pulls heavy ships | The profile fields and physics exist. Gunship (0.6) and Dreadnought (0.85) already drift; Carrier and Fortress are at 1.0 | **Narrowed** to new values for two ships, plus avoidance that knows the hull's size |
| Same rules for mines, gravity fields, jammers, EMP | Pull and slow work. Damage and EMP mostly miss a big hull (table below) | In, and **larger than the text suggests**: this is a rule change in shared code |
| Boss turrets hold fire when blocked | Built in Phases 8, 10, 11 and 12, from the hull centre | **Changed**: move the check to each gun |
| Corvette still fires because missiles curve | It fires; the missiles hit the wreck | **Changed**: make the missiles curve |
| Support Ship needs sight to repair or shield | Repair done in Phase 5 | **Narrowed** to the shield |
| Sniper holds fire | Done in Phase 4, hiding behind wrecks in Phase 6 | Nothing to do; keep its rows green |
| Carrier puts escorts "between itself and hostile turrets" | No turret targets a Carrier: every turret is on its side and the player has none | **Re-read** as: between itself and the player, who is what shoots at it |
| Wrecks and hazards as tools | Nothing built for the four | In, one simple use per ship |
| Capital wrecks | Nothing built. Two bosses never reach the wreck code | In |
| Art | Wreck pieces only | In; the largest existing wreck sprite is 110 px |
| Both harnesses | Ready | In. In shipped Assault levels, routes hide most brain rules |

**Hand-overs from earlier phases that name Phase 19 but are not in its scope text**

| Item | Recommendation | Reason |
|---|---|---|
| Enemy beams and rings hurting enemy parts | **Take, with hazards** | Same missing step (reaching parts), solved once. See B |
| Damaged look for plain hulls (every ship's *Known gaps*) | **Ask the owner** | The scope limits art, but `LowHealthSmoke` does it with none |
| Enemy hulls blocking sight | **Decline** | A Carrier is always surrounded by its own escorts and would silence them; three of the four have no body to hit. The author's text (§6.4) names it only as a way to hinder the Hacker Frigate |
| Squad-shared cover | **Decline** | A squad feature, not a heavy-ship one |
| Razor Drone inspecting debris while idle (§18.5) | **Decline**, owner may ask | Phase 14 passed it here. It moves every seeded hub Razor for a cosmetic leg. Declining leaves that sentence of §18.5 unbuilt |
| Wreckage of turrets and jammers | **Decline** | Not in the scope text; small structures already explode |
| Heavy ships on a route feeling hazards | **Decline** | A route is authored motion; Phase 15 made the follower its only writer |

## How shipped games solve it

| Finding | Tradeoff | Typical values | Source |
|---|---|---|---|
| Homeworld 3 lets larger destroyed ships serve as cover, and a missile tracking you hits the cover you duck behind | Cover that beats missiles gives the player a clear answer. Missiles that always curve take that answer away, so curving needs a limit | None given | [Game Rant interview](https://gamerant.com/homeworld-3-difficulty-changes-cover-system-good/) |
| A Homeworld 3 review lists cover as "unreliable": its ships got stuck on terrain or flew on the wrong side of it | AI that seeks cover fails visibly. Keep each use to one choice between points, with a time limit and a fallback | None given | [TechRadar review](https://www.techradar.com/gaming/homeworld-3-review) |
| Starsector scales a dying ship's blast with its collision radius, and collisions with wrecks deal damage by mass and speed, the heavier object doing more | Mass decides who wins a collision: a capital ship should smash a small wreck, not be stopped by it. The cost is that light wrecks are poor cover against it | Blast reaches at most 200 units past the ship's radius | [Starsector wiki, Damage](https://starsector.wiki.gg/wiki/Damage) |
| Switching between "seek" and "avoid" makes ships wiggle: seeking turns them straight back into the obstacle | A rocket needs one goal that already goes around, not two behaviours taking turns | None given | [L. Orchard, How To Avoid Smashing Into Things](https://blog.lmorchard.com/2014/01/18/ppd-avoidance/) |
| Reynolds: for avoidance it is enough that one bounding sphere avoids another; a set of smaller spheres follows a shape more closely | One circle is cheap but wasteful for a 208 × 448 hull. Several circles fit better and cost more code | None given | [Steering Behaviors, GDC 1999](https://www.red3d.com/cwr/steer/gdc99/) |

Seen only in search summaries, because the pages refused both fetch routes: a Starsector forum thread saying a slow capital ship gets stuck
behind hulks it cannot shoot through, and World of Tanks casting sight rays from several points on a vehicle. They agree with the
recommendations but nothing here rests on them. No source was found on how long a boss wreck should last or how big it should be; those
numbers are judgement.

## Approaches

### A. Mass and avoidance (R1, R2, R4)

| Option | For | Against |
|---|---|---|
| **A1. New config values** | No new code; same rule as every ship | Centre-only sampling: a bow can hang in a well unpulled |
| A2. Sample several points, add torque | Most physical | Writes rotation from a hazard, against a Phase 6 rule; brains own the heading |
| A3. A `mass` field that derives resistance | One number per ship | A second name for the same thing |

**Recommended: A1.** Starting values (*judgement*):

| Ship | Resistance | Drift at 90 / 150 px | Why |
|---|---|---|---|
| Heavy Gunship | 0.6 (keep) | 105 / 63 px/s | Its own 140 px/s gets it out |
| Carrier | 1.0 → 0.8 | 53 / 32 px/s | Seen, and under its 70 px/s. With no engines (28 px/s) it can be trapped, which is a good reward |
| Dreadnought | 0.85 (keep) | 39 / 24 px/s | Matches §18.6 |
| Space Fortress | 1.0 → 0.95 | 13 / 8 px/s | Heaviest: a visible creep that its slow hold correction must be able to beat |

Points the plan must settle here:

- The Carrier's Assault crossing is pinned at 90 ± 1 px/s through a slow field. Keep it by writing resistance 1.0 for the crossing, as the
  brain already does with avoidance.
- After overload the Carrier must not leave its leash circle. A pull can now carry it out, so either the retreat point or the promise gives way.
- Avoidance margins should cover the hull: at least half its width (Dreadnought 104, Fortress 176). Today the Dreadnought has 60.
- The Dreadnought flies along its own heading, so avoidance that bends only its velocity makes it slide sideways. It should turn its
  *desired heading* instead.

### B. Hazards, mines and blasts that reach a big hull (R3, R8, R9)

Both causes must be fixed: armour refuses the hit, and distance is measured to the centre.

| Option | For | Against |
|---|---|---|
| B1. Let armoured hulls take hazard damage | One line per ship | Hull health is not what kills these ships; the core is |
| **B2. A ship may offer its parts to a blast** | Hits what was near the blast; locks and wrecks already guard themselves; ordinary ships unchanged | New duck-typed question; each part in range takes the hit |
| B3. Add `enemy_parts` to the hazard groups | Smallest change | A ship's own wake and blasts would hit its own parts, since parts are not in its owner group |

**Recommended: B2.** The hazard code asks the ship which hurtboxes lie within the radius. A ship without that method behaves exactly as today,
so small-ship rows stay identical. For the four, distance is measured to the part.

- **Damage cap.** A well pulse is 5 per 0.5 s. If all seven Carrier parts take it, that is 70 per second across the ship. Cap one pulse to the
  nearest part, or to a fixed total. *Recommended: the nearest live part only.*
- **EMP.** Distance to the nearest edge of the hull instead of its centre, for the four only. The bosses' 0.4 share stays.
- **Beams and rings** can use the same question, with the owner check made against the host. This changes how a Twin-Laser wall or a turret
  beam treats a Carrier, so it is a separate task and the first candidate to cut.
- The Heavy Gunship's hull and its parts overlap on purpose. It already takes pulses on the hull; it should not take them twice.

### C. Jammers (R7)

The Corvette already swaps to Dumb rockets when the player stands in a lit jammer, because seekers fly straight there. The rocket mounts and
the torpedo tube on heavy ships and turrets do not ask. **Recommended:** the same check in `RocketBatteryMount.pick_kind()`, after the random
draw so no seed moves. An ordered kind (a route cue, or the Carrier's bank set to Pursuit) also needs a rule. The torpedo keeps steering inside
a jammer today; either it stops steering or the Dreadnought holds it. *Recommended: it flies straight, like every other seeker.*

### D. Line of sight for the guns (R11)

Measured by geometry (200,000 random wreck and player positions per cell, approximate gun positions, ships at their usual fighting range): of
the shots whose muzzle is blocked, the share the centre check **still lets through**.

| Gun | Wreck r 25 | r 40 | r 90 |
|---|---|---|---|
| Gunship battery | 32 % | 20 % | 9 % |
| Carrier side battery | 53 % | 35 % | 15 % |
| Fortress battery | 67 % | 50 % | 20 % |
| Dreadnought bow tube | 78 % | 64 % | 25 % |

About as many shots are held back although the muzzle is clear. The bow tube is shown for its position only; it fires past cover by rule.

| Option | For | Against |
|---|---|---|
| **D1. One ray per gun, from its muzzle, only when it could start or continue a shot** | Correct; what the player sees is what counts | Up to about seven rays a tick instead of one |
| D2. Keep the centre ray | Free | Wrong as above, and worse for the longest ship |
| D3. A few hull points shared by guns | Fewer rays | Another table to maintain |

**Recommended: D1**, as one shared helper used by all four and the Defense Turret. Keep the current rule that a hand-ticked row counts the line
as clear. The Gunship's and Carrier's route actions check no sight at all. An authored cue should still fire, so **leave routes alone**.

The pulse ring and bullet ring ignore cover. Leave them: they are area weapons.

### E. Missiles that curve (R12)

Measured: five launches per case at a target 700 px away, with the wreck halfway, up to 30 px off the line. "Today" is a still target.

| | Dies on the wreck today | With the prototype |
|---|---|---|
| Dumb, wreck r 25 / 40 / 80 | 5 of 5 each | unchanged, cannot steer |
| Pursuit, r 25 / 40 / 80 | 5 of 5 each | 0 of 40 (r 25 / 40 / 80 / 110, target still or drifting at 60 px/s); all 40 arrived |
| Warhead, r 25 / 40 / 80 | 5 of 5 each | 0 of 40; 37 arrived |

The prototype steers at the edge of the first blocker (its radius + 24 px) while that blocker lies across the path, and at the target otherwise.
It is one goal at a time, so it does not wiggle, and it uses the shipped turn rates.

| Option | For | Against |
|---|---|---|
| **E1. Steer round the first blocker, inside the existing guidance window** | Small; works; still limited by turn rate and time | Cover stops being a full answer to Pursuit rockets |
| E2. Launch the salvo off to the side | Visible arc | Pointless when nothing blocks; aim rows change |
| E3. Leave it, and correct the documents | Free | Fails the author's sentence in §28 |

**Recommended: E1, with limits that keep cover useful** (*judgement*): only Pursuit, Cluster and Warhead; only while guidance lasts; no curve
inside a jammer or after an EMP. Dumb rockets, submunitions and a blocker close to the player still stop them. A Corvette whose line is blocked
should not choose Dumb. The player's own homing missile is not part of this.

- The blocker should be found with `LineOfSight.first_blocker()`, because asteroids are not in the hazard registry. That means a ray per
  steering rocket per tick, so limit how often it is cast.
- Every rocket launcher shares this script, so turrets, the Gunship, Carrier, Fortress and Dreadnought gain it too.
- The dodge rows in `test_enemy_rockets.gd` run without blockers and must stay identical.

### F. Support Ship shield (R13)

With the line blocked, stop feeding the shield; it already lapses by itself when not fed. A short grace (*judgement* 0.5 s) avoids flicker as
wrecks drift past. The tether already dims. In Assault this affects brain-flown ships only; the route cue is authored and stays as it is.

### G. Capital wrecks (R10, R14)

| Option | For | Against |
|---|---|---|
| G1. One big circle | Simplest | A circle that fits a 208 × 448 hull is either tiny on it or a 448 px wall |
| **G2. Two or three pieces, each a normal one-circle `Wreck`** | Keeps every wreck rule; gaps to fly and shoot through; "obstacle around a destroyed capital ship" | More sprites; three slots of the alive cap |
| G3. A new wreck class with a real hull shape | Exact | Breaks "body is one circle", which avoidance, cover and yield rely on |

**Recommended: G2.** Pieces placed along the hull's axis with gaps wider than the player (64 px), drifting slowly apart.

| Ship | Pieces | Radius each | Notes |
|---|---|---|---|
| Heavy Gunship | 1 | 50 | Broken hull |
| Carrier | 2 | 65 | Bow and stern halves |
| Dreadnought | 3 | 70 | Bow, midship, stern |
| Space Fortress | 3 | 65 | Pieces of the ring, open centre |

Sizes, chances and lifetimes are *judgement*. Details that decide whether this is fair:

- **Spawning on the player.** A piece must not be solid while a ship overlaps it. Today a wreck ignores ships it was born on only for its
  own drift; its body is solid at once. Capital pieces need "solid once clear", with their contact damage armed only then too.
- **When.** Gunship and Carrier at death; the two bosses at the end of their 2.4 s sequence, or solid pieces would appear under the explosions.
- **Where in code.** The bosses override the death method, so they need an explicit call. The roll keeps using the brain's seeded generator, and
  still draws nothing without a hazard container.
- **Caps.** Count a capital ship's pieces as one entry, or one boss would retire three smaller wrecks and part of itself.
- **Assault.** Pieces drift down at 60 px/s and leave the screen, or fade after 30 s. In level 1 they will drift through the start of the section
  after the Fortress. Route ships pass through them; the player's and enemies' shots stop on them. The corridor must stay passable.
- **Not explosive.** The bosses already have a long explosion; a second blast on a player hugging the wreck would be unfair.
- **Destroyed parts on a living hull** stay as they are: they belong to the ship and block nothing.

**Heavy ships and existing wrecks.** All four fly through wrecks, because their bodies collide with nothing. Two honest choices: avoid them, or
crush them. *Recommended: both* — they steer round when cruising, and a ram or boost that meets a wreck destroys it. The Starsector mass rule
supports this, and it stops a 560 px/s ram from passing through a solid object as if it were not there.

**Art.** Nine pieces with G2. They should look like the ships' existing wreck textures: dark, burnt, no lights, no rim, real transparency.
Each is cut or drawn to its circle, so the collision matches the picture.

### H. Hazards as tools, one per ship (R5, R6)

| Ship | Use | Why this one |
|---|---|---|
| Heavy Gunship | In its emergency phase, prefer a boost that puts a wreck between it and the player | Its rear missiles already fire past cover, and will now curve |
| Carrier | Launched drones form a screen on the line to the player for a few seconds before attacking | §18.6, as re-read above |
| Space Fortress | When picking its next station point, score points with a wreck or well on the player's side higher, and never pick one inside a hazard | It already scores candidate points |
| Dreadnought | Choose the loiter direction that pushes the player toward a well or wreck | It already chooses a side; damage to its broadsides still decides first |

Each is one more term in a choice that exists, with a claim, a time limit and today's behaviour as the fallback. Each must leave a world without
hazards bit-identical.

**Carrier screen.** Reynolds-style interposing: a drone's goal is a point on the segment from Carrier to player. Drones stop real bullets, so the
screen protects parts. Two ways to order it:

| Option | For | Against |
|---|---|---|
| **H1. The child brain reads its host, as it does when idle** | Follows the existing `idle_host` link; no order in the message channel | Swarm, Fighter and Gatling brains each need a short phase |
| H2. The Carrier nudges its children's movers | One place | Two writers want the same ship |

**Recommended: H1, Swarm Drones first** (*judgement*: 180 px out, up to 4 s, once per launch, ended by the drone being hit or the player coming
close). It applies in Open Space and under the constrained brain. On a route the drones already fly authored paths.

## Risks, by weight

1. **Unseen work.** The hub's well is over 2,000 px from every heavy ship's anchor, and level heavies fly routes. Without a well or derelict near
   one of them, most of A and H never appears. Placing one is cheap but must pass the hub clearance sweep.
2. **Wrecks on top of the player** (see G). This is the likeliest way to make a boss victory end in a cheap death.
3. **Shared code.** `pulse_damage`, `EnemyRocket` and the wreck cap reach many ships. Each change must be opt-in and proven identical for the rest.
4. **Gate time.** GUT is at 216.8 s against a 240 s limit, and Phase 18 used 219 s as its ceiling. Start by buying room.
5. **Boss balance.** Hazards that hurt parts let a player farm a boss with a well. The nearest-part cap and the bosses' avoidance limit this.
6. **Cover loses value** if missiles curve too well. Keep the limits in E.
7. **Carrier leash and crossing promises** from Phases 10 and 18 meet a pull for the first time.
8. **Nothing has been play-tested** since Phase 1; every number here is again a first guess.

## Testing

- **Same spec in both harnesses** for: drift by ship, damage by hazard kind, EMP by hull edge, gun sight, curving rockets, shield line, wreck
  pieces. Only the movement constraint differs. Extend `mode_specs.gd` where it fits.
- **Real physics** for sight rays, blasts and wreck bodies, at 16× where no row has a tight tolerance. Hand ticks for drift, scoring and phases.
- **Controls that can fail:** no hazard gives bit-identical motion; the old centre ray fails the new gun row; today's rocket fails the curve row.
- **Must stay green unedited:** small-ship hazard rows, rocket dodge rows, `test_assault_determinism.gd`, hub seeds, layout lint.
- **Edited on purpose:** the config rows listed in `1-context.md`, and `HAZARD_PROFILES`, which should gain the two bosses.
- **Boundary cases:** player inside the hull at death; full wreck cap; no hazard container; a pulse during a death sequence; a locked core; a
  part exactly at the blast's radius; a blocker touching the player; a rocket whose guidance ends halfway round.

## Suggested order of work

1. Buy test time.
2. Gun sight per muzzle (D), Support Ship shield (F), jammer rule (C). Small and independent.
3. Curving rockets (E).
4. Hazards that reach a hull and EMP by edge (B), then mass values and avoidance (A). Beams and rings against parts last.
5. Wreck pieces: art, then the solid-once-clear rule and spawning, then the bosses' death hook, then crushing.
6. Tools: Fortress and Dreadnought choices, Gunship cover boost, Carrier screen.
7. Hub placement near one heavy ship, documents, dossier.

## Questions for the owner

| # | Question | Default |
|---|---|---|
| 1 | No turret in the game shoots at a Carrier. Should its escorts screen it from **you** instead? | Yes |
| 2 | How often should a capital ship leave a wreck? | Bosses always, Carrier 75 %, Heavy Gunship 50 % |
| 3 | Should enemy missiles really bend around wrecks? Cover then no longer stops guided ones | Yes, while guided; plain rockets still hit cover |
| 4 | Should wells, mines and blasts damage a Carrier's or boss's parts, so you can use them as a weapon? | Yes, one part per pulse |
| 5 | Should small and medium ships also smoke when nearly dead? Earlier phases left this here, but your scope limits new art; this needs none | Yes, as one small task, or skip it |
| 6 | May the hub get a gravity well or derelict near one heavy ship, so this can be seen? | Yes, one, near the Heavy Gunship |

## Questions the plan must settle

- Does the Carrier's leash promise allow a well to pull it out, and what brings it back?
- Exact values for avoidance margins and the Fortress's hold speed against its drift.
- Whether beams and rings against parts (B) stay in the phase.
- How the alive cap counts capital pieces, and what happens to placed structures' cover claims.
- How often a steering rocket looks for a blocker, and whether that keeps gate time.
- The rule for a jammer when the rocket kind was ordered rather than rolled.
- Which phases of the Fortress and Dreadnought ladders any new behaviour belongs to, so `phase_snapshot()` stays truthful.
- The phase's GUT ceiling.
