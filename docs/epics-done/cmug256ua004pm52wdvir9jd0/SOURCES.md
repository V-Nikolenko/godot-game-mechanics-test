# Enemy rework, phase 14: squad communication, idle profiles and emergent encounters — sources

Research: `docs/plans/cmug256ua004pm52wdvir9jd0/2-research.md` (context `1-context.md`); plan `3-plan.md` (revision 7; six review rounds in `4-review.md`). No web research was done in the build.
Every number the plan marks *judgement* is a starting value, **not play-tested**.

| Source | What it contributed | Where it shows up |
|---|---|---|
| `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §18, §18.5, §19, §37, §40, §41, §42 | The author's spec | `SquadComms`, reactions, idle profiles, the definitions, the acceptance replay |
| `ENEMIES.md` | Current implementation baseline | Brain families, the hub patrol list |
| Phase 2, 3, 5, 10, 13 hand-overs (`SquadController`, fighter pass ladder, ward choice, carrier hangars, `AnchorIdle` / director) | What the reactions hook into | "channel beside `SquadController`", the read floor, REGROUPING, the reinforcement |
| Review rounds 1-6 and the owner's send-backs | Revisions 2-7 | Read floor, trailing `ALLY_DAMAGED`, claim slots, `REACTION_HOLD` 24 s, `T_MOVE` player script, counted gate allotments |
| Per-task notes | Departures as built | `DECISIONS.md` -> *Phase 14, built in tN* and *Phase 14 - as built* |
