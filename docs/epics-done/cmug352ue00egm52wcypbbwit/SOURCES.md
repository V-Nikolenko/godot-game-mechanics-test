# Enemy rework, phase 20 — sources

From `docs/plans/cmug352ue00egm52wcypbbwit/2-research.md`, where each finding's tradeoff is written out.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| [helldivers.wiki.gg, Stratagem Jammer](https://helldivers.wiki.gg/wiki/Stratagem_Jammer) | A standing jammer takes the special tools, so it must be killable with basic weapons | The existing jammer already matches (primary fire and boost are never locked); unchanged |
| [Blizzard, Photon Cannons guide](https://news.blizzard.com/en-us/article/5963105/game-guide-protoss-photon-cannons) | A second power provider removes the clean "kill this, win" answer | The jammer is a separate link with a bonus, not another power source |
| [Griesemer & Butcher, GDC 2002, slide 16](https://www.halo.bungie.org/misc/gdc.2002.haloai/talk.html?page=16) | Players read toughness as intelligence, so a harder tier without HP must show something | No HP inflation kept (the owner's rule); each Very Hard branch is something visible |
| [Game Developer, anatomy of an attack in Dark Souls 3](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3) | A floor of about 340 ms for signal plus attack; short warnings feel unfair first | The broadside wall's warning floored at 0.5 s |
| [Game Developer, M. Stout, enemy attacks and telegraphing](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing) | The player must first know the damage is coming | Missing and hidden warnings were fixed before any warning was shortened |

**Tried and unreachable:** the Doom wiki and Giant Bomb pages on monster infighting (402 / 403 by every route). A search summary's
claim from them was treated as unverified and nothing rests on it. No developer source was found on a support structure that buffs
turrets.

**Measured on this project** (throw-away prototypes, not citable sources): the jammer link's effect (cooldown × 0.75 gave about 22 % more
rounds at the hub site); the site's own beam hurting the sector jammer (260 → 210 HP in 30 s); where the Corvette's rockets hit a
Carrier's drones; how often the answering beam comes; how long a covered vent hides the Gunship; the empty windows of level 1's
Carrier beams.

**Judgement, with no citable source:** the jammer-link design and every number in the report's *Numbers* table.
