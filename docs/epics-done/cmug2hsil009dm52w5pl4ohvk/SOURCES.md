# Enemy rework, phase 18 — sources

From `docs/plans/cmug2hsil009dm52w5pl4ohvk/2-research.md`, where each finding's tradeoff is written out.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| [shmups.wiki, Battle Garegga bosses](https://shmups.wiki/library/Battle_Garegga/Bosses) | Parts attack in turn and a dead one leaves a gap, so something else has to rise as the fight empties | The ladder adds weapons and tempo as parts fall; the per-part attack gate |
| [gamedeveloper.com, KM-2 Redwing](https://www.gamedeveloper.com/design/11-boss-battles-of-x-morph-defense-part-5-km-2-redwing) | A final ram must be interruptible; too many hitboxes make a fight long | `overload`'s ram ends on an EMP or the last engine; new weapons went onto existing parts, live caps unchanged |
| [gamedeveloper.com, Minions](https://gamedeveloper.com/design/minions-the-unloved-) | Added help must leave the fight winnable | Launch counts and caps kept; drones die with the Carrier |
| [gamedeveloper.com, Shmup bosses](https://gamedeveloper.com/design/video-game-boss-design-for-shmups) | A phase should change where the player stands; the end should be the most intense | The side beam, the broadside wall, the stern gun, the ram |
| [gamedeveloper.com, Boss battle design and structure](https://www.gamedeveloper.com/design/boss-battle-design-and-structure) | Teach the basic attack, escalate, then breathe | The slow `screen` phase with the beam and missiles not yet awake |

**Thin.** A search on capital-ship beams and fighter bays in space sims, and one on fair sweeping lasers, returned nothing usable. The
beam, ram and wall fairness rules come from this project's own `BEAMS.md`, the Dreadnought's ram and the player ships' speeds.

**Judgement, with no citable source:** every timing, range, health and speed in the report's *Numbers* table unless it names a rule.
