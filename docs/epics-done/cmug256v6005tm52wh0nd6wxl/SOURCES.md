# Enemy rework, phase 16 — sources

From `docs/plans/cmug256v6005tm52wh0nd6wxl/2-research.md` (findings F1-F6). No escalated task (t3) added sources of its own.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| https://learn.microsoft.com/en-us/halo-master-chief-collection/h3/ai/difficultylevels (Halo 3 difficulty globals) | Difficulty as per-difficulty factors over named behaviour parameters, plus per-difficulty content flags; its note that some globals are not linked up in code. No values published. | `EnemyDifficulty.FACTORS` and the per-config category maps; layout `difficulty_mask`; the roster gate's "every category reaches a field" row |
| https://halo.bungie.org/misc/gdc.2002.haloai/talk.html?page=16 (and pages 17, 19; Butcher & Griesemer, GDC 2002) | Players only read behaviour changes that are obvious (36 % "too easy" / 8 % "very intelligent" became 0 % / 43 % with more HP and damage) | Very Hard leans on visible branches (decoy line, feints, reversals, the lock tell); the level never adapts mid-run. HP scaling stays forbidden despite the finding |
| https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016- | Attack token pools with per-difficulty counts | Considered and rejected (owner choice 4); the bosses' existing `max_concurrent_attacks` is scaled instead |
| Kingdoms of Amalur stage manager (cited in Phase 14's `2-research.md`, F2) | Weighted attack capacity round a target | Same rejection |
| https://www.readkong.com/page/the-ai-systems-of-left-4-dead-michael-booth-valve-9664541 (text mirror of Booth's slides) | "Amplitude is not changed, frequency is": pacing values | `EnemyDifficulty.DIRECTOR`: budget, reinforcement allowance and dynamic interval scale; the director's logic and caps do not |
| https://www.rpgsite.net/feature/10287-hades-pact-of-punishment-heat-modifiers-and-how-to-maximize-your-rewards | Higher tiers add behaviour separately from stat scaling | Very Hard's additive branches |
| https://wiki.maribelhearn.com/wiki/Touhou_15:_Legacy_of_Lunatic_Kingdom/Doremy_Sweet | One authored pattern with per-difficulty variants | Per-difficulty spawn / cue / event masks on one layout; level 1's variants |
| https://humanbenchmark.com/tests/reactiontime/statistics | Median simple reaction 273 ms | The 0.25 s global telegraph floor; per-field floors; decoys change what is telegraphed rather than how long |
| https://www.playstation.com/en-us/games/the-last-of-us-part-ii/accessibility/ | Separate per-axis difficulty settings | Not built: one setting (they multiply the test matrix) |

**Tried and unreachable or thin:** GameSpot's Doom Eternal difficulty article (403, also through `scripts/fetch-page.sh`);
hades.fandom.com (402 / Cloudflare 403); Valve's Left 4 Dead PDF (glyph-encoded fonts, no text; the mirror above was used); an 80.lv
Doom GDC write-up (opened, nothing on tokens). Devil May Cry 3's "Dante Must Die" behaviour was a search snippet only; the page was
not opened.

**Judgement, with no citable source:** every factor, per-level value, floor and ceiling; the director and squad-channel numbers; the
list of fields that are never tagged; level 1's variants.
