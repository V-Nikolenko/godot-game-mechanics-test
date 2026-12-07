# Enemy rework, phase 13: Open Space EncounterDirector — sources

The research stage's findings are in `docs/plans/cmug256tu0045m52w1pbuu54i/2-research.md` (with the context in `1-context.md`); the plan is `3-plan.md` (revision 4; three review rounds in `4-review.md`).
No new web research was done in the build. Every number the plan marks *judgement* is a starting value, **not play-tested**.

| Source | What it contributed | Where it shows up |
|---|---|---|
| `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §32, §3.3, §33, §38, §2, §3.2, §19, §40, §41 | The author's spec | The director, placement, lifecycle, leash, Salvage event, the four dynamic definitions |
| `ENEMIES.md` Part 1 §6 | The hub spawn path and the unbounded plane | Hub migration; the 6000 px sector disc and 2000 px safe radius |
| Research findings F1-F8 (encounter pacing, budgets, cleanup dwell, leash anti-flap, search, salvage channel) | The starting numbers | 45 s / 90-150 s pacing, 30 budget, 30 s dwell, 2 s grace, 5 s search, salvage 120-200 s |
| Phases 2, 10, 11, 12 hand-overs (`AnchorIdle`, carrier children, boss escorts, the Dreadnought drag) | Runtime children and RETURNING | Adoption routes 1-4, `EncounterCatalog.tether_for()` bespoke rule |
| Plan reviews (3 rounds) and the owner's send-backs | Revisions 2-4 | Dynamic leash terms, edge-triggered unit leash, `hold_home`, per-member tethers |
| Per-task notes | Departures as built | `DECISIONS.md` → *Phase 13, built in tN* and *Phase 13 - as built* |
