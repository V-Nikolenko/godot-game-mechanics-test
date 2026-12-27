# Enemy rework, phase 19 — sources

From `docs/plans/cmug2tp2h00abm52wh93kw10d/2-research.md`, where each finding's tradeoff is written out.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| [Game Rant, Homeworld 3 interview](https://gamerant.com/homeworld-3-difficulty-changes-cover-system-good/) | Large dead ships as cover; cover that beats missiles gives a clear answer, so curving needs a limit | Capital wreck pieces; `CoverDetour`'s hug range, plain rockets still hit |
| [TechRadar, Homeworld 3 review](https://www.techradar.com/gaming/homeworld-3-review) | AI that seeks cover fails visibly | The Gunship's cover boost is one choice with a fixed window and today's boost as the fallback |
| [Starsector wiki, Damage](https://starsector.wiki.gg/wiki/Damage) | Mass decides who wins a collision | `HullCrusher`: a capital hull crushes wrecks |
| [L. Orchard, How To Avoid Smashing Into Things](https://blog.lmorchard.com/2014/01/18/ppd-avoidance/) | Alternating seek and avoid makes a ship wiggle | A rocket steers at one goal that already goes round |
| [C. Reynolds, Steering Behaviors (GDC 1999)](https://www.red3d.com/cwr/steer/gdc99/) | One bounding sphere is enough for avoidance, several follow a shape better; interposing between two ships | Wreck pieces stay one circle each; the drone screen's point on the line to the player |

**Tried and unreachable** (seen only as search summaries, nothing rests on them): a Starsector forum thread on a slow capital ship stuck
behind hulks, and World of Tanks casting sight rays from several points on a vehicle.

**Measured on this project** (throw-away prototypes, not citable sources): the share of blocked shots a hull-centre sight ray lets through
(32–78 % behind a small wreck), rockets getting past wrecks, the avoidance values that keep each hull clear, the Gunship's boost overshoot.

**Judgement, with no citable source:** how long a capital wreck lasts and how big it is, and every other number in the report's *Numbers*
table.
