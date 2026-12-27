# Enemy rework, phase 17 — sources

Merged from `docs/plans/cmug256vl006dm52w4lr1k3yt/2-research.md`, where each finding's tradeoff is written out. All seven pages
were opened during the research.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| [XAG 102, contrast](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/102) | 3:1 for large elements; an outline has to work against every background | `scripts/lib/sprite_edge.gd` (`MIN_CONTRAST` 3.0, both the hub and the cloud colour), `test_sprite_readability.gd` |
| [XAG 103, colour is not the only cue](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/103) | Spend shape where a mistake costs the player | The Bomber's bay doors (`BayOpen`) beside its light |
| [How Valve makes art to enhance gameplay](https://gamedeveloper.com/art/in-depth-how-valve-makes-art-to-enhance-gameplay) (an article summary, not the talk) | Rim highlights separate characters from backgrounds; a rim is a commitment for the whole cast | The rim pass over every failing hull and piece of ordnance |
| [How to reduce visual confusion](https://www.gamedeveloper.com/design/how-to-reduce-visual-confusion-in-your-game) | Competing bright things cancel; set a ranking | Ranking bullet > state light > edge > hull |
| [The anatomy of a shmup](https://gamedeveloper.com/design/the-anatomy-of-a-shmup) | Bullets stay on top; off-screen enemies should not shoot | Rim contrast kept below bullets; the missing off-screen marker recorded as the largest gap |
| [Crafting the visuals of 20XX](https://www.gamedeveloper.com/design/crafting-the-visuals-of-i-20xx-i-for-maximum-comprehensibility) | Every attack gets an obvious tell | Tells made to look clearer (light size and colour), never longer |
| [Godot forum, project-hygiene docks](https://forum.godotengine.org/t/three-small-project-hygiene-docks-dead-code-stale-todos-unused-assets/146007) | Static unused-asset scans miss runtime paths | Orphans deleted once, by a read list; no permanent orphan gate |

**Thin or unreachable.** No developer postmortem on dark enemies over dark space was found, only forum comments seen in search
results and not opened. No source on the cost of rim shaders in Godot. Searches for "every implementation must have a test"
meta-tests found only small projects, and one dev.to article returned 404; the both-modes gate rests on this repository's own
roster gates.

**Judgement, with no citable source:** the 60 % outline floor, the rim colours, the 2 px reach, the light scales 1.0 / 1.5 / 2.0,
the Bomber's 0.5 s bay warning, the 215 s gate-time line. The size bands (24–36 up to 320–512 px) are the owner's, not a genre
standard. The contrast figures behind the plan were measured on still images with no code-drawn effects and no stars.
