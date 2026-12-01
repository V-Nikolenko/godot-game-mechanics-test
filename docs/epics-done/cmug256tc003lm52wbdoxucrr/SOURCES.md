# Enemy rework, phase 12: Dreadnought hunting boss — sources

The research stage's findings are in `docs/plans/cmug256tc003lm52wbdoxucrr/2-research.md` and the plan (`3-plan.md`, revision 4; reviews in `4-review.md`). No new web research was done in the
build. Every number the plan marks *judgement* is a starting value, **not play-tested**.

| Source | What it contributed | Where it shows up |
|---|---|---|
| `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §9, §10, §21–26, §40, §41, §43 | The author's spec | Everything; the checklist in `dreadnought/ENEMY.md` |
| `ENEMIES.md` (naming note) | "Fortuna Space Station" collides with "station" | Never "station" for a boss |
| Phase 10 (`EnemyModule`, `ModularHull`, `TurretMountBuilder`, the Carrier's armoured hull and axes) | Parts, mounts, hull rule | Eight parts, nose local +y |
| Phase 11 (`global/boss/`, the fortress, its density method) | Phase driver, bubbles, bays, death sequence, frozen density bounds | Two drivers, `BossReinforcements`, `test_dreadnought_density.gd` |
| Ram Corvette (Ph4), Pursuit Bomb (`EnemyOrdnance`), `ReactorField`, Rocket Battery | Ram timings, torpedo, wake puff, fan | `RamLane` cycle, `energy_torpedo.tscn`, `EngineWake`, `MISSILE_FAN` |
| Plan reviews (3 rounds) and the owner's two send-backs | Revisions 2–4 | Plan §8; the per-part gate, turn-taking, 110° tube arc, ram line-up |
| Per-task notes | Departures as built | `DECISIONS.md` → *Phase 12, built in tN* and *Phase 12 - as built* |
