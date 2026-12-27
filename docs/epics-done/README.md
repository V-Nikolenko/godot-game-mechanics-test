# Completed epics

One folder per finished epic. Written at the moment the epic completes, while the detail is still
recoverable — reconstructing it later from commits and diffs is far more expensive and less
accurate.

```
docs/epics-done/<epic-slug>/
├── REPORT.md      the epic in full: what was built, how it was verified, what changed course
├── PRD.md         what was asked for and why, as finally understood
└── SOURCES.md     every external source consulted, with what each contributed
```

The per-feature working artifacts stay in `docs/plans/<slug>/` — this folder is the durable
summary, not a copy of them. `REPORT.md` links back to the plan directories rather than
duplicating their content.

## Why this exists

An unattended loop produces a lot of decisions nobody watched being made. Six weeks later the
questions are always the same: why is it built this way, what else was considered, where did
these numbers come from, and what is known to be unfinished. This folder answers those without
re-reading the diff.

## Index

| Epic | Folder | Shipped | One-line |
|---|---|---|---|
| Level 1 space-station mini-boss | [`station-mini-boss/`](station-mini-boss/) | 2026-09-01 → 2026-09-03, six cycles | A two-phase cores-and-turrets mini-boss that gates Level 1's third section. Built, gated, armed, reinforced and staged, with 93 tests — **never played by a human**, and its hull sprite currently renders opaque. |
| Enemy rework, phase 1: mode-neutral enemy AI architecture | [`cmufklb100001p92xs1ey2fb1/`](cmufklb100001p92xs1ey2fb1/) | 2026-09-25 → 2026-09-27, 16 tasks | The `EnemyBrain`/`EnemyMover`/`AttackController`/`DefenseProfile`/`TargetInfo`/`ProjectileLifetime` architecture the rest of the 20-phase roster rework builds on, plus the Drone Interceptor ported onto it as proof — **never played by a human**, and the Assault corridor constraint is untested by any real AI-driven enemy yet. |
| Enemy rework, phase 2: Swarm Drone, Razor Drone and squad roles | [`cmufs7ek60001nm2x6d0bt2et/`](cmufs7ek60001nm2x6d0bt2et/) | 2026-09-27 → 2026-09-28, 20 tasks | The two contact-damage drones on the phase-1 stack, `SquadController`, `AnchorIdle`, `ContactProfile`/`ContactBlast`, `StateLight`, and level 1's and the hub's drone spawns moved onto them — **never played by a human**; level 1's new density and the `StateLight` cues at Assault speed are unwatched. |
| Enemy rework, phase 3: Fighter, Gatling Interceptor and the bullet family | [`cmufs7ekv000lnm2x7nbswijy/`](cmufs7ekv000lnm2x7nbswijy/) | 2026-09-28 → 2026-10-07, 19 tasks | The Fighter's attack runs, the Gatling's pressure windows and convergence fire, the four pooled enemy rounds, `BurstClock`/`DubinsPath`/`WFormation`, hub patrols, and all 64 of level 1's fighter/Gatling spawns off rails — **never played by a human**; squad separation after a death and the feel of level 1's density are open. |
| Enemy rework, phase 4: Bomber, Sniper and Ram Corvette | [`cmufs7ele0015nm2xvag3vrwc/`](cmufs7ele0015nm2xvag3vrwc/) | 2026-10-07 → 2026-10-14, 23 tasks | Persistent enemy ordnance, a relocating rail-shot Sniper and an armoured Ram Corvette with three breakable plates, on new primitives (`break_contact`, real line of sight, `persist_after_owner_death`, `ArmorQuery` / `ArmorPlate`, the ARMOR contact profile), with all 50 of level 1's sniper / ram / bomber spawns off rails and the three on the hub patrol — **never played by a human**; the 73.2 s ram clears Cloud Descent's deadline by only 0.40 s, and the mine wall, the sniper's lock window and the ram's plate read are unwatched. |
| Enemy rework, phase 5: Missile Corvette, rockets and the Support/Shield Ship | [`cmufs7elw001pnm2xr3b6fteb/`](cmufs7elw001pnm2xr3b6fteb/) | 2026-10-15 → 2026-10-19, 18 tasks | The `EnemyRocket` family, the Missile Corvette, the `EnemyShield` + `HurtBox` absorb hook, `BaseEnemy.repair()` / `accept_tow()` and the Support Ship, in the hub and level 1 — **never played by a human**; play-feel (telegraph fairness, shield readability) is untested headless. |
| Enemy rework, phase 10: modular damage, Heavy Gunship and Carrier | [`cmug23oo90029m52wae4clve0/`](cmug23oo90029m52wae4clve0/) | 2026-11-10 → 2026-11-18, 13 tasks | `EnemyModule` / `ModularHull`, ship-mounted turrets, the Heavy Gunship and the Carrier with parts that stay as wreckage, placed in the hub and level 1 — **never played by a human**. |
| Enemy rework, phase 16: behaviour-driven difficulty tiers | [`cmug256v6005tm52wh0nd6wxl/`](cmug256v6005tm52wh0nd6wxl/) | 2026-12-23 | Easy / Normal / Hard / Very Hard change how enemies behave, never their HP or damage; Normal is unchanged. **Never played by a human**; the raised boss attack caps have no effect against one player. |
| Enemy rework, phase 17: roster readability pass, design checklist audit and cleanup | [`cmug256vl006dm52w4lr1k3yt/`](cmug256vl006dm52w4lr1k3yt/) | 2026-12-23 → 2026-12-24, 20 tasks | Every enemy readable against space and clouds, sized to its class, with one state language, a combat verb, a design checklist and a row on one roster page. **Never played by a human.** |
| Enemy rework, phase 18: Carrier and Heavy Gunship on the shared boss machinery | [`cmug2hsil009dm52w5pl4ohvk/`](cmug2hsil009dm52w5pl4ohvk/) | 2026-12-24 → 2026-12-25, 16 tasks | The Carrier fights in four phases with hangar-launched escorts, a side beam and a final ram; the Heavy Gunship fires a broadside wall when hot; ram and exhaust code shared with the Dreadnought. **Never played by a human.** |
| Enemy rework, phase 19: hazards, line of sight and wrecks for the heavy ships and bosses | [`cmug2tp2h00abm52wh93kw10d/`](cmug2tp2h00abm52wh93kw10d/) | 2026-12-26, 19 tasks | Wells, mines and EMP reach the four heavy ships; each gun checks its own line; guided missiles bend round wrecks; dead capital ships leave cover. **Never played by a human.** |
| Enemy rework, phase 20: late-system integration and the close of the rework | [`cmug352ue00egm52wcypbbwit/`](cmug352ue00egm52wcypbbwit/) | 2026-12-26 → 2026-12-27, 17 tasks | Turret groups linked to jamming towers, difficulty tiers for the heavy ships' newer behaviour, the missing boss warnings, the final roster, and one play-check list for the whole rework. **Never played by a human.** |


`foundations-test-harness-uid-integrity-art-pipeline` also completed (GUT bootstrap, UID integrity
test, PixelLab pipeline) but predates this folder, so it has no dossier — its record is the plan
directories and commits `79da62b`, `94e251d`, `fc4992d`.
