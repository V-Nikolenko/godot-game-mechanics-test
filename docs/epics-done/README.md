# Completed epics

One folder per finished epic. Written at the moment the epic completes, while the detail is still
recoverable — reconstructing it later from commits and diffs is far more expensive and less
accurate.

```
docs/epics-done/<epic id>/
├── REPORT.md      the epic in full: what was built, how it was verified, what changed course
├── PRD.md         what was asked for and why, as finally understood
└── SOURCES.md     every external source consulted, with what each contributed
```

The per-feature working artifacts stay in `docs/plans/<id>/` — this folder is the durable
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
| Open-space mouse aiming: inertial turn-to-cursor | [`open-space-mouse-aiming-inertial-turn-to-cursor-with-a-contr/`](open-space-mouse-aiming-inertial-turn-to-cursor-with-a-contr/) | 2026-09-13 → 2026-09-15, 9 tasks | The open-space ship turns towards the mouse cursor with inertia, the steering scheme is a saved setting, and one controller alone writes the ship's rotation. |
| Enemy rework, phase 1: mode-neutral enemy AI architecture | [`cmufklb100001p92xs1ey2fb1/`](cmufklb100001p92xs1ey2fb1/) | 2026-09-25 → 2026-09-27, 16 tasks | The `EnemyBrain`/`EnemyMover`/`AttackController`/`DefenseProfile`/`TargetInfo`/`ProjectileLifetime` architecture the rest of the 20-phase roster rework builds on, plus the Drone Interceptor ported onto it as proof — **never played by a human**, and the Assault corridor constraint is untested by any real AI-driven enemy yet. |
| Enemy rework, phase 2: Swarm Drone, Razor Drone and squad roles | [`cmufs7ek60001nm2x6d0bt2et/`](cmufs7ek60001nm2x6d0bt2et/) | 2026-09-27 → 2026-09-28, 20 tasks | The two contact-damage drones on the phase-1 stack, `SquadController`, `AnchorIdle`, `ContactProfile`/`ContactBlast`, `StateLight`, and level 1's and the hub's drone spawns moved onto them — **never played by a human**; level 1's new density and the `StateLight` cues at Assault speed are unwatched. |
| Enemy rework, phase 3: Fighter, Gatling Interceptor and the bullet family | [`cmufs7ekv000lnm2x7nbswijy/`](cmufs7ekv000lnm2x7nbswijy/) | 2026-09-28 → 2026-10-07, 19 tasks | The Fighter's attack runs, the Gatling's pressure windows and convergence fire, the four pooled enemy rounds, `BurstClock`/`DubinsPath`/`WFormation`, hub patrols, and all 64 of level 1's fighter/Gatling spawns off rails — **never played by a human**; squad separation after a death and the feel of level 1's density are open. |
| Enemy rework, phase 4: Bomber, Sniper and Ram Corvette | [`cmufs7ele0015nm2xvag3vrwc/`](cmufs7ele0015nm2xvag3vrwc/) | 2026-10-07 → 2026-10-14, 23 tasks | Persistent enemy ordnance, a relocating rail-shot Sniper and an armoured Ram Corvette with three breakable plates, on new primitives (`break_contact`, real line of sight, `persist_after_owner_death`, `ArmorQuery` / `ArmorPlate`, the ARMOR contact profile), with all 50 of level 1's sniper / ram / bomber spawns off rails and the three on the hub patrol — **never played by a human**; the 73.2 s ram clears Cloud Descent's deadline by only 0.40 s, and the mine wall, the sniper's lock window and the ram's plate read are unwatched. |
| Enemy rework, phase 5: Missile Corvette, rockets and the Support/Shield Ship | [`cmufs7elw001pnm2xr3b6fteb/`](cmufs7elw001pnm2xr3b6fteb/) | 2026-10-15 → 2026-10-19, 18 tasks | The `EnemyRocket` family, the Missile Corvette, the `EnemyShield` + `HurtBox` absorb hook, `BaseEnemy.repair()` / `accept_tow()` and the Support Ship, in the hub and level 1 — **never played by a human**; play-feel (telegraph fairness, shield readability) is untested headless. |
| Enemy rework, phase 6: hazard perception, gravity wells, anomalies and wreck fields | [`cmug23om70001m52wqfwclf3l/`](cmug23om70001m52wqfwclf3l/) | 2026-10-19 → 2026-10-21, 19 tasks | Hazards pull and slow ships, enemies steer round them, and destroyed ships leave wrecks that block sight and enemy rounds. **Never played by a human.** |
| Enemy rework, phase 7: mines, minefields and the Mine Layer | [`cmug23omu000lm52wu7rak0q5/`](cmug23omu000lm52wu7rak0q5/) | 2026-10-22 → 2026-10-27, 16 tasks | One mine family with six variants, placed minefields, the Mine Layer, and boost disruption on the player. **Never played by a human.** |
| Enemy rework, phase 8: energy weapons, defense turrets and Twin-Laser Drones | [`cmug23ona0015m52w4t1m73bc/`](cmug23ona0015m52w4t1m73bc/) | 2026-10-27 → 2026-11-06, 21 tasks | Enemy beams and pulse rings, turret groups, laser fences, Twin-Laser Drones and the Laser Tender, in the hub and level 1. **Never played by a human.** |
| Enemy rework, phase 9: electronic warfare | [`cmug23onr001pm52w9swwophy/`](cmug23onr001pm52w9swwophy/) | 2026-11-06 → 2026-11-10, 15 tasks | Jamming towers lock the player's abilities and rockets, the Hacker Frigate takes over homing rockets, and EMP affects both sides. **Never played by a human.** |
| Enemy rework, phase 10: modular damage, Heavy Gunship and Carrier | [`cmug23oo90029m52wae4clve0/`](cmug23oo90029m52wae4clve0/) | 2026-11-10 → 2026-11-18, 13 tasks | `EnemyModule` / `ModularHull`, ship-mounted turrets, the Heavy Gunship and the Carrier with parts that stay as wreckage, placed in the hub and level 1 — **never played by a human**. |
| Enemy rework, phase 11: Space Fortress 2.0 and machine-driven boss reinforcements | [`cmug256so0031m52wbxomst72/`](cmug256so0031m52wbxomst72/) | 2026-11-22 → 2026-11-24, 16 tasks | A boss of destructible parts with a phase ladder and escorts replaced the space station in level 1 and patrols the hub. **Never played by a human.** |
| Enemy rework, phase 12: Dreadnought hunting boss | [`cmug256tc003lm52wbdoxucrr/`](cmug256tc003lm52wbdoxucrr/) | 2026-11-25 → 2026-12-02, 15 tasks | A second boss hunts the player, loses its parts in any order, leaves a damaging wake and rams; it patrols the hub. **Never played by a human.** |
| Enemy rework, phase 13: Open Space EncounterDirector and encounter-owned enemy lifecycle | [`cmug256tu0045m52w1pbuu54i/`](cmug256tu0045m52w1pbuu54i/) | 2026-12-02 → 2026-12-07, 14 tasks | Hub enemies belong to encounters that spawn, search, leash, return and clean up, with a Salvage Drone event. **Never played by a human.** |
| Enemy rework, phase 14: squad communication, idle profiles and emergent encounters | [`cmug256ua004pm52wdvir9jd0/`](cmug256ua004pm52wdvir9jd0/) | 2026-12-07 → 2026-12-14, 16 tasks | Encounter members share facts and react to them, move believably while idle, and a broken strike group can call a carrier. **Never played by a human.** |
| Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI | [`cmug256uq0059m52wv34kmb52/`](cmug256uq0059m52wv34kmb52/) | 2026-12-14 → 2026-12-22, 27 tasks | A level is a scene drawn in the editor, checked by rules and flown on authored routes; level 1 plays from its layout. **Never played by a human**, and the editor tools were never seen. |
| Enemy rework, phase 16: behaviour-driven difficulty tiers | [`cmug256v6005tm52wh0nd6wxl/`](cmug256v6005tm52wh0nd6wxl/) | 2026-12-23 | Easy / Normal / Hard / Very Hard change how enemies behave, never their HP or damage; Normal is unchanged. **Never played by a human**; the raised boss attack caps have no effect against one player. |
| Enemy rework, phase 17: roster readability pass, design checklist audit and cleanup | [`cmug256vl006dm52w4lr1k3yt/`](cmug256vl006dm52w4lr1k3yt/) | 2026-12-23 → 2026-12-24, 20 tasks | Every enemy readable against space and clouds, sized to its class, with one state language, a combat verb, a design checklist and a row on one roster page. **Never played by a human.** |
| Enemy rework, phase 18: Carrier and Heavy Gunship on the shared boss machinery | [`cmug2hsil009dm52w5pl4ohvk/`](cmug2hsil009dm52w5pl4ohvk/) | 2026-12-24 → 2026-12-25, 16 tasks | The Carrier fights in four phases with hangar-launched escorts, a side beam and a final ram; the Heavy Gunship fires a broadside wall when hot; ram and exhaust code shared with the Dreadnought. **Never played by a human.** |
| Enemy rework, phase 19: hazards, line of sight and wrecks for the heavy ships and bosses | [`cmug2tp2h00abm52wh93kw10d/`](cmug2tp2h00abm52wh93kw10d/) | 2026-12-26, 19 tasks | Wells, mines and EMP reach the four heavy ships; each gun checks its own line; guided missiles bend round wrecks; dead capital ships leave cover. **Never played by a human.** |
| Enemy rework, phase 20: late-system integration and the close of the rework | [`cmug352ue00egm52wcypbbwit/`](cmug352ue00egm52wcypbbwit/) | 2026-12-26 → 2026-12-27, 17 tasks | Turret groups linked to jamming towers, difficulty tiers for the heavy ships' newer behaviour, the missing boss warnings, the final roster, and one play-check list for the whole rework. **Never played by a human.** |
| Documentation foundation: audit, target structure, writing standards, game reference and docs skill | [`cmy68mrz002q7pk2xlnkzetnm/`](cmy68mrz002q7pk2xlnkzetnm/) | 2026-12-27 → 2026-12-28, 9 tasks | Writing rules and templates, one index of all game content, a list of where documents and the game disagree, one documentation skill and a check for broken links. Most element documents are not written yet. |
| Claude Code harness and code standards: a short `CLAUDE.md`, scoped rules and Godot 4.6 coding rules | [`cmy6kycm3006vo32xi7nityas/`](cmy6kycm3006vo32xi7nityas/) | 2026-12-28, 15 tasks | `CLAUDE.md` went from 611 lines to under 100, with a record of where every passage went; one page of coding rules, seven path-scoped rules, and a size limit in the gate. Whether sessions work better for it is not measured. |


`foundations-test-harness-uid-integrity-art-pipeline` also completed (GUT bootstrap, UID integrity
test, PixelLab pipeline) but predates this folder, so it has no dossier — its record is the plan
directories and commits `79da62b`, `94e251d`, `fc4992d`.
