# Research — Phase 20: late-system integration

Code facts, measurements and the pre-audit table are in [`1-context.md`](1-context.md) (findings `A1`–`A15`, requirements `R1`–`R10`).

## Scope check

The epic text was written before Phases 16–19 were built. Against the code:

| Part of the scope | What is true now | Change to the scope |
|---|---|---|
| Turret group ↔ jammer | Not built. The hub's sector jammer already stands beside the defence site with the site inside its field, but nothing links them, **and the site's own beam damages the jammer today** (measured: 260 → 210 HP in 30 s from one bearing) | Full scope, plus that bug |
| "This phase makes a steering enemy rocket strike the Carrier's escorts" | **It already does**, in both modes. What is missing is a test, and a place where it happens: only `strike_group` brings a Corvette near a Carrier, and only when its Carrier reinforcement arrives (roll weight 0.25) | Shrinks to tests, an encounter and documentation. No rocket code |
| Tiers for the Phase 18 behaviour | Partly done. The side beam's period, the ram's cooldown and warning and the attack cap are tuned, and every gun mount added in Phase 18 inherits the mount maps | Fill the holes: side beam warning, recovery window, prediction, and the Very Hard branches |
| Tiers for the Phase 19 behaviour | Nothing is tuned, and most of the numbers **may not be**: `*radius*`, `*range*`, `hazard_*`, `wreck_*` and `shield_*` fields are on the forbidden list | Tune the *use* of a tactic (on, off, how eager), not its geometry |
| "No HP inflation" | Gated already by `test_difficulty_identity.gd` | Nothing to build |
| Audit rerun | Pre-audited here: 15 findings, of which A1–A9 are missing, hidden or misleading lights | Fix, then rerun the gates |
| Both-modes invariant | Green for all 28 enemies. The two bosses have no `phases` entry in the shared table | Two entries, one small change to the spec |
| `ENEMIES.md` | It is the pre-rework snapshot inside the idea folder; the living roster is `docs/enemy-roster.md` | Keep the old text as history, put the final roster on top |

**Handed to Phase 20 by earlier phases, but not in this epic's scope text.** Proposed answers:

| Item | From | Proposal |
|---|---|---|
| Boss burst-cannon warnings, Fortress core ring cue | 17, 18 | **Take**: it is the visual-state gap the audit is for (A2–A5) |
| Dreadnought ram white at the freeze; Bomber bay latch | 17 | **Take**: one-line and small (A6, A9) |
| Dying twice in one frame | 17, 18 | **Take**: small, and it can pay the salvage reward twice (A10) |
| Smoke falls | 19 | **Take if the owner agrees**: one line, but it also changes the player's ship (A11) |
| Broadside wall's 0.48 s warning at Very Hard | 18 | **Take**: floor and registry rule (§3) |
| Heavy Gunship's rocket guidance held at Normal | 16, 18 | **Take**: the reason (self-hits) is gone since its rockets pass through it |
| Difficulty of beams, rings, mines, bombs, laser walls, hazards | 16 | **Leave out**, except the Carrier's side beam and the jammer. They are older than Phase 18, their timing fields are on the forbidden list, and each needs its own fairness rules |
| Attack tokens, morale | 14, 17 | **Leave out**: new systems, no requirement in this scope |
| Switching a dark group back on | 8 | **Leave out**: it would undo the reward for killing the source |
| Third weapon at once on Fortress and Dreadnought ("one more gun") | 16, 18 | **Leave out**: it needs wider gun arcs. The documents should stop pointing at a phase |
| Fence posts and twin drones ignoring the mission's difficulty | 16 | **Leave out**: no visible effect in level 1 |
| Dreadnought U-turns beside a well, farming a boss with a well | 19 | **Play-test first**: balance questions, not integration |

## Findings from shipped games and developers

| Finding | Tradeoff | Typical values | Source |
|---|---|---|---|
| Helldivers 2's Stratagem Jammer is a standing objective that takes away the player's special tools in a radius. It is switched off at a terminal at its base, then destroyed | The player must go in **without** the tools it blocks, so the way in has to be winnable with basic weapons. Our jammer matches: primary fire and boost are never locked | 150 m radius; every stratagem but one | [helldivers.wiki.gg](https://helldivers.wiki.gg/wiki/Stratagem_Jammer) |
| StarCraft II's cannons go dead when the pylon powering them dies; Blizzard's guide says to power them from several pylons "this way your cannons will remain operational even if the enemy targets your power grid" | A second provider removes the clean "kill this, win" answer. Making the jammer another power source would weaken the existing one: the group stays lit while **any** provider lives | one power source per group is what we ship | [Blizzard, Photon Cannons](https://news.blizzard.com/en-us/article/5963105/game-guide-protoss-photon-cannons) |
| Bungie's Halo playtests: with weak enemies 36 % of players said "too easy" and 8 % said "very intelligent"; after raising hit points and damage, 0 % and 43 % | This argues **against** our rule: toughness reads as intelligence. We keep "no HP inflation" (it is the owner's rule and is gated), so a Very Hard branch must be something the player can *see*, or it will not be noticed | 8 % → 43 % | [Griesemer & Butcher, GDC 2002, slide 16](https://www.halo.bungie.org/misc/gdc.2002.haloai/talk.html?page=16) |
| A Dark Souls 3 analysis puts the floor for signal plus attack at 340 ms, and calls going below it for difficulty "very unfortunate" | Shorter warnings are the cheapest difficulty and the first to feel unfair. Our 0.25 s floor is a start-up time only; the attack still has to travel. The wall's 0.48 s is above the floor but leaves 5 ms to get out of the way | 340 ms signal + attack; 240 ms bait pose; 170 ms end pose | [Game Developer](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3) |
| Mike Stout: a telegraph need not be long, but "the player must first know the damage is coming" | It supports fixing the missing boss warnings (A1–A5) before shortening any warning on harder levels | – | [Game Developer](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing) |

Not usable: the Doom wikis and Giant Bomb pages on monster infighting answered 402 / 403 to every route, including `fetch-page.sh`. A search summary
said players put weak monsters between themselves and stronger ones; I could not read the pages, so treat that as unverified. No developer source was found
on "a support structure that buffs turrets"; the design in §1 is a judgement call. **All tuning numbers below are judgement.**

## 1. The jammer link

**Requirement:** while the jammer stands it helps the turrets; destroying it weakens the group.

| Option | For | Against |
|---|---|---|
| a. Jammer as another power provider (`add_power_provider()`) | No new code | At the hub the group would need two kills to go dark, which weakens the power source. Alone it is just a second power source. It "disables", not "weakens" |
| b. **Bonus while lit, shock when it dies** | Different from the power source; follows the visible field; works with the pulsed jammer's rhythm; an EMP on the jammer cuts it for a while | Needs a factor in `TurretMount` and pool sizing |
| c. Better aim only (`lead_blend`) | One number | Not visible in the measurement, and it can miss a circling player more |
| d. Shared sight, or longer notice range | Fits "jamming" | The turrets already notice at 900 px, beyond the field |

**Recommended: b.**

- `TurretGroup.link_jammer(node)`, beside `add_power_provider()`. The link is **on** while the jammer lives, its field is ACTIVE and not suppressed.
- While on: every member turret's cooldown × 0.75 (measured +22 % rounds). Telegraphs, damage, range and aim are untouched, so no fairness rule moves.
- When the jammer is **killed**: the bonus ends for good and every member that answers EMP is stunned for about 2 s through the existing `apply_emp()`. That shows an
  overlay, stops every gun and drops generator bubbles. If the jammer merely drifts out of an Assault view, the link ends with no shock.
- Killing the power source still darkens the whole group; the jammer keeps jamming the player. The two targets then differ: jammer = safer fight, source = end
  of the fight.
- The jammer joins the group's `owner_group`, which also ends the friendly fire found above.
- Seen as: amber-white lines from tower to turrets while on, drawn the way `PowerSource` draws its own.
- Difficulty: put the factor on `JammingStructureConfig`, for example `[0.9, 0.75, 0.7, 0.65]`; that ends its `EXEMPT` entry.

**Placement.** Hub: link the *existing* `SectorJammer` node by an exported path. It must stay a direct child of `EnemyContainer`, or the clearance sweep loses
it, and as a path link it gets no generator bubble. Assault: a new preset with a local jammer as a slot. Replacing level 1's lone jammer (62.0 s, world x 480) with such a
pair gave **zero lint errors at all four difficulties**. That is weak evidence: the density rule counts route ships, not standing structures, so crowding there is unmeasured.

## 2. The escort bait

- **Tests:** a real Corvette Pursuit rocket against a Carrier's launched drones, in both modes, with a control where nothing stands on the line. Fix the
  geometry on the line: 150 px off it nothing is hit. Add one row that a rocket is never steered round a ship, because `CoverDetour` learning about
  ships would silently end the counterplay.
- **A place for it:** a thirteenth dynamic encounter with one Carrier and one Missile Corvette (threat 16 + 5 = 21, inside Normal's budget of 30; like every Carrier
  encounter, never on Easy). Appending keeps the first twelve in place, though it changes which one a given roll picks. The alternative, adding a Corvette to
  `carrier_escort` (22 → 27), makes that group much heavier.
- **Reward:** two Pursuit hits kill a drone, and a kill by an enemy weapon already scores for the player. Raising `impact_damage` would also change Ram plates, wrecks and every
  other friendly hit, so leave it.

## 3. Difficulty

### Verdict per number

"Leave" means geometry, a fairness bound or a ladder rule. Values are Easy / Normal / Hard / Very Hard.

| Behaviour | Proposal |
|---|---|
| **Carrier** side beam warning | New config field 1.2 s, category `telegraph` (1.56 / 1.2 / 1.02 / 1.0, floor 1.0), passed as `start(telegraph_override)`. The Assault floor line and the busy-time rule must read it too |
| Carrier ram aim | `ram_lead_min` / `ram_lead_max` as `lead`: the Dreadnought already does this, the Carrier does not |
| Carrier rest after a ram | `ram_recover_seconds` 2.6 / 2.0 / 1.7 / 1.6 (`telegraph`, like the Gunship's vent: longer is a bigger opening) |
| Carrier drone screen | `guard_seconds` 3 / 6 / 7 / 8 |
| Carrier shields, thresholds, turn cap, beam arc, exhaust, live caps | Leave |
| **Heavy Gunship** wall warning | Floor 0.50 s on that mount, and a registry rule "warning ≥ time to leave" at all four levels |
| Gunship heat limit | 3 / 4 / 4 / 5 bursts before it vents |
| Gunship rear rockets | Remove `rocket_difficulty_cap()` after re-running its self-hit rows at Very Hard |
| Gunship cover boost | Geometry: leave. Easy: off |
| **Space Fortress** danger zones | `danger_side_bonus` 0 / 250 / 350 / 450; Easy then only avoids them |
| **Dreadnought** herding | On / off flag, off on Easy |
| Guided rockets going round cover | Flag on `EnemyRocket`, off on Easy, so hiding behind a wreck always works there. The launchers' swap from Dumb to Pursuit has to follow it |
| Drag, avoidance, wreck chances and sizes, ghosts, crushing, sight cache, shield sight grace, smoke | Leave (forbidden names, geometry or cosmetics) |

### A Very Hard branch per heavy ship

Each is a config bool `[false, false, false, true]`, as the Sniper's decoy is, and each keeps its full warning.

| Ship | Candidate | For | Against |
|---|---|---|---|
| Carrier | **Answering beam:** if the player crosses to the other side while one side beam burns, the other side's beam comes due when the first ends, once per period | Visible, punishes the habit Normal teaches; one clock to change | "Never both at once" must hold; Open Space only |
| Carrier | A second ram straight after the first | Dramatic | The last phase lasts about 5 s of focused fire, so few players would see it |
| Heavy Gunship | **Vents behind cover:** it boosts behind a wreck when it starts to vent, with the code it uses when nearly dead | Uses the Phase 19 tactic; readable; the answer is to fly round | Only where a wreck is near |
| Heavy Gunship | A wall fired straight out of a break-away boost | Works everywhere | Takes back the safety that rushing it earns |

Recommended: the two in bold. The Gunship's needs a prototype, because it can take away the player's best moment. Fortress and Dreadnought got no new attack in
Phases 18–19, so the flags above are enough for them.

### Assault

Route ships are always Normal, so none of this reaches level 1. Follow Phase 16's pattern with `difficulty_mask` on existing cues: Easy drops one Carrier `side_beam` cue; Very Hard adds
one cue. The `missiles` and `stern_gun` cues do nothing until the core is open. Added beam cues must stay inside the clean windows `test_level1_patterns.gd` checks.
For §40, the tier branches still run in the Assault harness (the constrained brain), including rows that a branch stays off where its rule says so.

## 4. Audit, documents and test time

- **Order:** boss warnings and the hidden Carrier light first (A1–A6), since shorter warnings on Hard are only fair if they can be seen.
- **Keep it found:** extend `test_state_light_sizes.gd` with a rule that a light is not under a later, opaque sibling. It would have caught A1 and A4.
- No new art is needed. If moving a light is not enough, a light mount is the only candidate.
- **Documents:** `ENEMY.md` of the ships touched, `docs/enemy-roster.md`, `STRUCTURE.md`, `ENEMIES.md`, the stale lines in A15, then the dossier.
- **Test time:** the clean baseline is 220.1 s of GUT time. My rough estimate for this phase is 6–9 s of new rows. The harness kills the gate at about 300 s in total;
  the project's own line is 240 s of GUT time, and the total was 240 s. Options: (1) speed up the fighter sweep that alone costs about 36 s, bit-identically (Phase 12 t1's rule 4);
  (2) convert waits in `test_wreck_spawning.gd` and `test_enemy_ordnance.gd`, which spend half or more of their time idle; (3) let this last phase end at 230 s. Recommended: 2, then 3.

## Risks

- **Everything rests on unplayed numbers.** Phases 17–19 were never play-tested, and this phase tunes on top of them.
- **Stacked pressure in the hub:** linked turrets, Hard cooldowns and a locked ability bar at once. Easy's 0.9 factor and the 2 s shock are the relief.
- **Easy flags remove behaviour,** so each needs a row that Normal is still bit-identical.
- **Light order in Godot** was reasoned from the scene tree. Nobody can see it in this environment, so the owner should look at A1.

## Outside this phase, worth the owner's attention

`cutscenes/intro/intro_cutscene.tscn` and the Voeter K05M mission still point at `res://assault/scenes/levels/level_1.tscn`, which does not exist, and the Fortuna race
mission's path is an absolute Windows path. Phase 17 reported that a first launch cannot reach level 1 this way. The paths are still broken at this commit, and no phase owns them.
